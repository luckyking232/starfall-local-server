import hashlib
import json
import struct
import tempfile
import unittest
import warnings
import zipfile
from pathlib import Path


def compressed_payload(path, info):
    with path.open("rb") as archive:
        archive.seek(info.header_offset + 26)
        name_length, extra_length = struct.unpack("<HH", archive.read(4))
        archive.seek(name_length + extra_length, 1)
        return archive.read(info.compress_size)


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.source = root / "input.apk"
        self.output = root / "output.apk"
        self.extra = root / "extra.bin"
        self.extra.write_bytes(b"payload")
        with zipfile.ZipFile(self.source, "w") as archive:
            info = zipfile.ZipInfo("assets/unchanged.bin", (2024, 5, 4, 3, 2, 0))
            info.comment = b"entry comment"
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100640 << 16
            archive.writestr(info, b"untouched" * 100, compresslevel=0)
            archive.writestr("assets/replace.bin", b"old")
            archive.writestr("META-INF/MANIFEST.MF", b"stale")
            archive.writestr("META-INF/OLD.SF", b"stale")
            archive.writestr("META-INF/OLD.RSA", b"stale")
            archive.writestr("META-INF/services/example.Service", b"keep")

    def test_rebuild_preserves_payload_metadata_and_has_unique_entries(self):
        from tools.package_apk import rebuild_apk

        before = hashlib.sha256(self.source.read_bytes()).hexdigest()
        entries = rebuild_apk(
            self.source, self.output,
            replacements={"assets/replace.bin": b"new"},
            additions={"assets/new.bin": self.extra},
        )
        with zipfile.ZipFile(self.source) as source, zipfile.ZipFile(self.output) as output:
            self.assertEqual(output.namelist(), [
                "assets/unchanged.bin", "assets/replace.bin",
                "META-INF/services/example.Service", "assets/new.bin",
            ])
            self.assertIsNone(output.testzip())
            self.assertEqual(output.read("assets/replace.bin"), b"new")
            self.assertEqual(output.read("assets/new.bin"), b"payload")
            old = source.getinfo("assets/unchanged.bin")
            new = output.getinfo(old.filename)
            for attr in ("date_time", "comment", "compress_type", "compress_size", "external_attr", "CRC"):
                self.assertEqual(getattr(old, attr), getattr(new, attr))
            self.assertEqual(compressed_payload(self.source, old), compressed_payload(self.output, new))
            self.assertEqual(output.read(old.filename), source.read(old.filename))
        self.assertEqual(hashlib.sha256(self.source.read_bytes()).hexdigest(), before)
        self.assertEqual([entry["source"] for entry in entries], [
            "original", "replacement", "original", "addition",
        ])
        second_output = self.output.with_name("second.apk")
        rebuild_apk(
            self.source, second_output,
            additions={"assets/new.bin": self.extra},
            replacements={"assets/replace.bin": b"new"},
        )
        self.assertEqual(self.output.read_bytes(), second_output.read_bytes())

    def test_rebuild_rejects_collision_and_keeps_existing_output(self):
        from tools.package_apk import rebuild_apk

        self.output.write_bytes(b"retain")
        for options in (
            {"additions": {"assets/replace.bin": self.extra}},
            {"replacements": {"assets/missing.bin": self.extra}},
            {"additions": {"assets/../bad.bin": self.extra}},
            {"additions": {"META-INF/SIG-INVALID": self.extra}},
        ):
            with self.subTest(options=options), self.assertRaises(ValueError):
                rebuild_apk(self.source, self.output, **options)
            self.assertEqual(self.output.read_bytes(), b"retain")
        with self.assertRaises(ValueError):
            rebuild_apk(self.source, self.source)
        with self.assertRaises(ValueError):
            rebuild_apk(self.source, self.extra, additions={"assets/new.bin": self.extra})
        with zipfile.ZipFile(self.source) as source:
            self.assertEqual(source.read("assets/replace.bin"), b"old")

    def test_rebuild_rejects_duplicate_source_paths(self):
        from tools.package_apk import rebuild_apk

        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(self.source, "a") as archive:
                archive.writestr("assets/replace.bin", b"duplicate")
        with self.assertRaisesRegex(ValueError, "duplicate"):
            rebuild_apk(self.source, self.output)
        self.assertFalse(self.output.exists())

    def test_zip32_serializes_unsigned_offset_without_zip64(self):
        from tools.package_apk import central_record, end_record

        info = zipfile.ZipInfo("assets/large")
        info.CRC = 0
        info.file_size = info.compress_size = 0x80000010
        info.header_offset = 0x80000123
        central = central_record(info)
        end = end_record(1, len(central), 0xF0000000)
        self.assertEqual(struct.unpack_from("<II", central, 20), (0x80000010, 0x80000010))
        self.assertEqual(struct.unpack_from("<I", central, 42)[0], 0x80000123)
        self.assertEqual(struct.unpack_from("<I", end, 16)[0], 0xF0000000)
        self.assertEqual(len(end), 22)
        info.header_offset = 0xFFFFFFFF
        with self.assertRaisesRegex(ValueError, "ZIP32"):
            central_record(info)
        with self.assertRaisesRegex(ValueError, "ZIP32"):
            end_record(1, len(central), 0xFFFFFFFF)

    def test_zip32_end_accepts_maximum_total_size_below_four_gib(self):
        from tools.package_apk import end_record

        central_size = 128
        offset = 0xFFFFFFFF - central_size - 22
        end = end_record(1, central_size, offset)
        self.assertEqual(struct.unpack_from("<II", end, 12), (central_size, offset))
        with self.assertRaisesRegex(ValueError, "ZIP32"):
            end_record(1, central_size, offset + 1)

    def test_playerassets_override_replaces_only_the_update_toggle(self):
        from tools.package_apk import override_playerassets

        source = b'{"config":{"updatable":true,"table":[[4030100150,42]]},"meta":{"value":"updatable"}}'
        expected = json.loads(source)
        expected["config"]["updatable"] = False
        self.assertEqual(json.loads(override_playerassets(source, False)), expected)
        with self.assertRaises(ValueError):
            override_playerassets(b'{"updatable":true,"nested":{"updatable":true}}', False)
        with self.assertRaises(ValueError):
            override_playerassets(b'{"updatable":"true"}', False)

    def test_playerassets_override_preserves_exact_bytes_of_other_values(self):
        from tools.package_apk import override_playerassets

        fixtures = [
            b'{ "updatable" : true, "precise": 0.1234567890123456789 }\r\n',
            (b'\xef\xbb\xbf{ "large": 1e400, "nested": [{ "\\u0075pdatable" : true }],\r\n'
             b'  "note": "\\"updatable\\":true", "path": "\\/" }\r\n'),
        ]
        for source in fixtures:
            with self.subTest(source=source):
                expected = source.replace(b' : true', b' : false')
                self.assertEqual(override_playerassets(source, False), expected)
                self.assertEqual(override_playerassets(source, True), source)
                self.assertEqual(override_playerassets(expected, True), source)

    def test_playerassets_override_rejects_duplicate_decoded_keys(self):
        from tools.package_apk import override_playerassets

        with self.assertRaisesRegex(ValueError, "duplicate JSON key"):
            override_playerassets(b'{"updatable":true,"\\u0075pdatable":false}', False)


NO_STRING = 0xFFFFFFFF
ANDROID_NAMESPACE = "http://schemas.android.com/apk/res/android"
OLD_PACKAGE = "com.example.old"
NEW_PACKAGE = "dev.fallstar.standalone"


def binary_xml(*, utf8):
    pool = [ANDROID_NAMESPACE, "label", "name", "exported", "taskAffinity", "authorities",
            "permission", "manifest", "application", "provider", "uses-permission",
            "activity", "intent-filter", "action", "category", "package",
            OLD_PACKAGE, "com.ano.gshell.AnoApplication", ".Splash", "com.original.Provider",
            OLD_PACKAGE + ".file;other.unrelated;" + OLD_PACKAGE + ".extra",
            OLD_PACKAGE + ".perm.PUSH", "android.intent.action.MAIN",
            "android.intent.category.LAUNCHER", "original label"]
    strings = bytearray()
    offsets = []
    for value in pool:
        offsets.append(len(strings))
        if utf8:
            data = value.encode("utf-8")
            strings.extend(bytes((len(value), len(data))) + data + b"\0")
        else:
            data = value.encode("utf-16-le")
            strings.extend(struct.pack("<H", len(data) // 2) + data + b"\0\0")
    strings.extend(b"\0" * (-len(strings) % 4))
    base = 28 + len(pool) * 4
    pool_chunk = struct.pack("<HHI5I", 1, 28, base + len(strings),
                             len(pool), 0, 0x100 if utf8 else 0, base, 0)
    pool_chunk += struct.pack(f"<{len(pool)}I", *offsets) + strings
    resource_map = struct.pack("<HHI7I", 0x180, 8, 36, 0, 0x01010001, 0x01010003,
                               0x01010010, 0x01010012, 0x01010018, 0x01010006)

    def start(name, *attrs):
        record = struct.pack("<HHI4I6H", 0x102, 16, 36 + len(attrs) * 20,
                             1, NO_STRING, NO_STRING, pool.index(name), 20, 20,
                             len(attrs), 0, 0, 0)
        for key, value in attrs:
            namespace = NO_STRING if key == "package" else 0
            value_index = pool.index(value)
            record += struct.pack("<IIIHBBI", namespace, pool.index(key), value_index,
                                  8, 0, 3, value_index)
        return record

    def end(name):
        return struct.pack("<HHI4I", 0x103, 16, 24, 1, NO_STRING, NO_STRING, pool.index(name))

    chunks = b"".join([
        pool_chunk, resource_map,
        start("manifest", ("package", OLD_PACKAGE)),
        start("permission", ("name", pool[21])), end("permission"),
        start("uses-permission", ("name", pool[21])), end("uses-permission"),
        start("application", ("label", pool[24]), ("name", pool[17])),
        start("activity", ("name", pool[18]), ("taskAffinity", OLD_PACKAGE)),
        start("intent-filter"), start("action", ("name", pool[22])), end("action"),
        start("category", ("name", pool[23])), end("category"), end("intent-filter"), end("activity"),
        start("provider", ("name", pool[19]), ("authorities", pool[20]), ("permission", pool[21])),
        end("provider"), end("application"), end("manifest"),
    ])
    return struct.pack("<HHI", 3, 8, 8 + len(chunks)) + chunks


def read_binary_elements(data):
    """Read the fields under test independently from the production writer."""
    count, _, flags, strings_start, _ = struct.unpack_from("<5I", data, 16)
    utf8 = bool(flags & 0x100)
    pool = []
    for index in range(count):
        start = 8 + strings_start + struct.unpack_from("<I", data, 36 + index * 4)[0]
        if utf8:
            size = data[start + 1]
            pool.append(data[start + 2:start + 2 + size].decode("utf-8"))
        else:
            size = struct.unpack_from("<H", data, start)[0] * 2
            pool.append(data[start + 2:start + 2 + size].decode("utf-16-le"))
    cursor = 8
    nodes = []
    parents = []
    while cursor < len(data):
        kind, header, size = struct.unpack_from("<HHI", data, cursor)
        if kind == 0x102:
            _, tag, attr_start, attr_size, attr_count = struct.unpack_from("<IIHHH", data, cursor + header)
            attrs = {}
            for index in range(attr_count):
                offset = cursor + header + attr_start + attr_size * index
                _, key, raw, _, _, type_, value = struct.unpack_from("<IIIHBBI", data, offset)
                attrs[pool[key]] = pool[value] if type_ == 3 else value
                if type_ == 3:
                    assert raw == value
            nodes.append((tuple(parents), pool[tag], attrs))
            parents.append(attrs.get("name", pool[tag]))
        elif kind == 0x103:
            parents.pop()
        cursor += size
    return nodes


class ManifestTests(unittest.TestCase):
    def test_identity_keeps_application_and_component_names(self):
        from tools.package_apk import rewrite_manifest

        for utf8 in (True, False):
            with self.subTest(utf8=utf8):
                elements = read_binary_elements(rewrite_manifest(binary_xml(utf8=utf8), NEW_PACKAGE, "星落·单机版🌟"))
                by_tag = {tag: attrs for _, tag, attrs in elements}
                self.assertEqual(by_tag["manifest"]["package"], NEW_PACKAGE)
                self.assertEqual(by_tag["application"]["label"], "星落·单机版🌟")
                self.assertEqual(by_tag["application"]["name"], "com.ano.gshell.AnoApplication")
                self.assertEqual(by_tag["activity"]["name"], OLD_PACKAGE + ".Splash")
                self.assertEqual(by_tag["activity"]["taskAffinity"], NEW_PACKAGE)
                self.assertEqual(by_tag["provider"]["name"], "com.original.Provider")
                self.assertEqual(by_tag["provider"]["authorities"], NEW_PACKAGE + ".file;other.unrelated;" + NEW_PACKAGE + ".extra")
                for tag, attr in (("permission", "name"), ("uses-permission", "name"), ("provider", "permission")):
                    self.assertEqual(by_tag[tag][attr], NEW_PACKAGE + ".perm.PUSH")

    def test_boot_activity_gets_launcher_without_erasing_original_activity(self):
        from tools.package_apk import rewrite_manifest

        launcher = NEW_PACKAGE + ".BootActivity"
        nodes = read_binary_elements(rewrite_manifest(
            binary_xml(utf8=True), NEW_PACKAGE, "Starfall", launcher_class=launcher,
        ))
        self.assertEqual([attrs["name"] for _, tag, attrs in nodes if tag == "activity"],
                         [OLD_PACKAGE + ".Splash", launcher])
        self.assertEqual([parents for parents, tag, attrs in nodes
                          if tag == "category" and attrs["name"] == "android.intent.category.LAUNCHER"],
                         [("manifest", "com.ano.gshell.AnoApplication", launcher, "intent-filter")])
        self.assertEqual([attrs["exported"] for _, tag, attrs in nodes
                          if tag == "activity" and attrs["name"] == launcher], [0xFFFFFFFF])
        self.assertEqual([attrs["screenOrientation"] for _, tag, attrs in nodes
                          if tag == "activity" and attrs["name"] == launcher], [0])

    def test_application_change_and_permission_removal_are_explicit(self):
        from tools.package_apk import rewrite_manifest

        configured = NEW_PACKAGE + ".StandaloneApplication"
        elements = read_binary_elements(rewrite_manifest(
            binary_xml(utf8=False), NEW_PACKAGE, "Starfall",
            application_class=configured, remove_permissions={OLD_PACKAGE + ".perm.PUSH"},
        ))
        self.assertEqual([attrs["name"] for _, tag, attrs in elements if tag == "application"], [configured])
        self.assertEqual([attrs["name"] for _, tag, attrs in elements if tag == "permission"],
                         [NEW_PACKAGE + ".perm.PUSH"])
        self.assertFalse(any(tag == "uses-permission" for _, tag, _ in elements))
        with self.assertRaisesRegex(ValueError, "permission"):
            rewrite_manifest(binary_xml(utf8=False), NEW_PACKAGE, "Starfall",
                             remove_permissions={"android.permission.NOT_IN_FIXTURE"})

    def test_rejects_truncated_binary_manifest(self):
        from tools.package_apk import rewrite_manifest

        with self.assertRaisesRegex(ValueError, "binary XML"):
            rewrite_manifest(binary_xml(utf8=False)[:-7], NEW_PACKAGE, "Starfall")


if __name__ == "__main__":
    unittest.main()
