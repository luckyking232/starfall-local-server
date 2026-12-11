import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
import zipfile
import zlib

from test_package_apk import (NEW_PACKAGE, OLD_PACKAGE, binary_xml, compressed_payload,
                              read_binary_elements, resource_table)
from tools import package_apk as apk


STUB = "Bundles/a3823a6ad7a5012068c80df2e86ebe11.bundle"
VERSION = "134405862109014364"
PRIVATE_PATH = r"E:\private\personal-archive.json"
SDK_CONFIG = "assets/pnsdk/config.json"
HOST_ASSET = "assets/offline/host.dex"
NATIVE_FILENAME = "libstarfall_bootstrap.so"
NATIVE_ABIS = ("arm64-v8a", "armeabi-v7a")
ORIGINAL_NATIVE = [f"lib/{abi}/libunity.so" for abi in NATIVE_ABIS]
RUNTIME = {
    "entry.lua": b"return 'local entry'\n",
    "StandaloneBootstrap.lua": b"return 'bootstrap'\n",
    "StandaloneStore.lua": b"return 'store'\n",
    "StandaloneJson.lua": b"return 'json'\n",
}
HOST_CLASSES = ("Ldev/fallstar/standalone/NativeBootstrap;", "Ldev/fallstar/standalone/NativeBridge;",
                "Ldev/fallstar/standalone/ResourcePreparer;")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def checksum_dex(code):
    code[12:32] = hashlib.sha1(code[32:]).digest()
    struct.pack_into("<I", code, 8, zlib.adler32(code[12:]))
    return bytes(code)


def host_dex(*classes):
    descriptors = sorted(classes)
    size = len(descriptors)
    string_ids = 112
    type_ids = string_ids + size * 4
    class_defs = type_ids + size * 4
    data_start = class_defs + size * 32
    strings = bytearray()
    offsets = []
    for descriptor in descriptors:
        offsets.append(data_start + len(strings))
        strings.extend(bytes([len(descriptor)]) + descriptor.encode("ascii") + b"\0")
    strings.extend(bytes(-len(strings) % 4))
    map_offset = data_start + len(strings)
    map_items = [(0, 1, 0), (1, size, string_ids), (2, size, type_ids), (6, size, class_defs),
                 (0x2002, size, data_start), (0x1000, 1, map_offset)]
    data = strings + struct.pack("<I", len(map_items))
    for kind, count, offset in map_items:
        data += struct.pack("<HHII", kind, 0, count, offset)
    code = bytearray(112)
    code[:8] = b"dex\n035\0"
    struct.pack_into("<20I", code, 32, data_start + len(data), 112, 0x12345678, 0, 0, map_offset,
                     size, string_ids, size, type_ids, 0, 0, 0, 0, 0, 0, size, class_defs,
                     len(data), data_start)
    code.extend(struct.pack(f"<{size}I", *offsets))
    code.extend(struct.pack(f"<{size}I", *range(size)))
    for index in range(size):
        code.extend(struct.pack("<8I", index, 1, 0xFFFFFFFF, 0, 0xFFFFFFFF, 0, 0, 0))
    code.extend(data)
    return checksum_dex(code)


class BuildInventoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        from tools import build_host, build_native

        temporary = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temporary.cleanup)
        root = Path(temporary.name)
        dex = root / "classes.dex"
        build_host.build(build_host.require_android_sdk(), dex, None)
        cls.plugin_data = dex.read_bytes()
        cls.native_data = {}
        for abi in NATIVE_ABIS:
            path = root / abi / NATIVE_FILENAME
            build_native.build(path, abi)
            cls.native_data[abi] = path.read_bytes()

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.project = self.root / "project"
        self.stage = self.root / "stage"
        self.stub = self.root / "replacement.bundle"
        self.source = self.root / "official.apk"
        self.dex = self.root / "host.dex"
        self.seed = self.project / "config/local-seed.json"
        self.output = self.root / "standalone.apk"
        self.inventory = self.root / "inventory.json"
        self.manifest = self.root / "manifest.json"
        self.player_versions = b'{  "version": 134405862109014364 }\r\n'
        self.bundle_versions = b'{"version":134405862109014364,   "a": []}\n\n'
        self.player_config = b'{ "updatable" : true, "large": 134405862109014364 }\r\n'
        self.sdk_config = ('{\r\n  "nested": {"term_method":"luanch", "text":"本地 A } [ B"},\r\n'
                           '  "term_method" : "luanch", "value": 0.123456789012345678901234567890,\r\n'
                           '  "build": 134405862109014364, "literal": "\\\"term_method\\\":\\\"luanch\\\""\r\n}\r\n').encode("utf-8")
        self.payloads = {"PlayerAssets/versions.json": self.player_versions,
                         "PlayerAssets/playerassets.json": self.player_config,
                         "PlayerAssets/playerassets.assets": b"original native asset",
                         "Bundles/versions.json": self.bundle_versions,
                         "Bundles/a.bundle": b"an incremental bundle",
                         STUB: b"original live-data bundle"}
        self.stub.write_bytes(b"offline stub bundle")
        self.dex.write_bytes(self.plugin_data)
        self.native = {}
        for abi, data in self.native_data.items():
            path = self.project / ".local/native" / abi / NATIVE_FILENAME
            path.parent.mkdir(parents=True)
            path.write_bytes(data)
            self.native[abi] = path
        self.seed.parent.mkdir(parents=True)
        self.seed.write_bytes((Path(__file__).resolve().parents[1] / "config/local-seed.json").read_bytes())
        (self.project / "runtime").mkdir()
        for name, data in RUNTIME.items():
            (self.project / "runtime" / name).write_bytes(data)
        self.stage_rows = []
        for name, data in self.payloads.items():
            target = self.stage / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            self.stage_rows.append({"path": name, "size": len(data), "md5": hashlib.md5(data).hexdigest(),
                                    "source": PRIVATE_PATH, "method": "hardlink"})
        (self.stage / "Bundles/unlisted.bundle").write_bytes(b"skip unlisted file")
        self.write_stage_manifest()
        self.write_source_apk()

    def write_source_apk(self):
        original_xml = apk.BinaryManifest(binary_xml(utf8=False))
        for index, chunk in enumerate(original_xml.chunks):
            if apk.chunk_header(chunk)[0] == apk.START_ELEMENT:
                tag, attrs = original_xml.fields(chunk)
                if tag == "uses-permission":
                    original_xml.replace_string(chunk, attrs[(apk.ANDROID, "name")], "android.permission.INTERNET")
                    break
        original_xml.chunks[index + 2:index + 2] = [
            *original_xml.element("uses-permission", name="android.permission.READ_PHONE_STATE"),
            *original_xml.element("uses-permission", name="android.permission.VIBRATE"),
        ]
        table, (self.package_offset,) = resource_table(OLD_PACKAGE)
        self.old_dex_files = ["classes.dex", *[f"classes{i}.dex" for i in range(2, 7)]]
        with zipfile.ZipFile(self.source, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr(apk.MANIFEST, original_xml.encode())
            archive.writestr(apk.RESOURCE_TABLE, table)
            archive.writestr(SDK_CONFIG, self.sdk_config)
            archive.writestr("META-INF/OLD.SF", b"old signature")
            for name in ORIGINAL_NATIVE:
                archive.writestr(name, b"original native library " + name.encode("ascii"))
            for name in self.old_dex_files:
                archive.writestr(name, (name.encode() + b"\x12\x34") * 100)
            for name, data in self.payloads.items():
                if name.startswith("PlayerAssets/"):
                    archive.writestr(f"assets/{name}", data)

    def write_stage_manifest(self):
        data = {"version": 1, "snapshot_timestamp": int(VERSION), "files": self.stage_rows}
        (self.stage / "staging-manifest.json").write_text(json.dumps(data), encoding="utf-8")

    def build_inputs(self, identity_options=None):
        from tools import build

        stats = {"source_bytes": self.source.stat().st_size, "source_sha256": digest(self.source.read_bytes()),
                 "player_files": 3, "player_bytes": sum(len(d) for k, d in self.payloads.items()
                                                       if k.startswith("PlayerAssets/")),
                 "bundle_files": 3, "bundle_bytes": sum(len(d) for k, d in self.payloads.items()
                                                         if k.startswith("Bundles/")),
                 "stub_bytes": self.stub.stat().st_size, "original_native_files": len(ORIGINAL_NATIVE)}
        stats.update(identity_options or {})
        inputs = build.ReleaseInputs(self.project, self.source, self.stage, self.stub, self.dex)
        return inputs, build.FixedInputs(**stats)

    def build(self, *, plan_only=False, output=None, identity_options=None):
        from tools import build

        inputs, identity = self.build_inputs(identity_options)
        return build.write_release(inputs, identity, output or self.output,
                                   self.inventory, self.manifest, plan_only=plan_only)

    def test_plan_uses_only_listed_bundles_and_maps_actual_stub_and_runtime(self):
        self.build(plan_only=True)
        self.assertFalse(self.output.exists())
        manifest = json.loads(self.manifest.read_bytes())
        self.assertEqual(set(manifest), {"schema", "resourceVersion", "releaseId", "files"})
        self.assertEqual(manifest["schema"], 1)
        self.assertEqual(manifest["resourceVersion"], VERSION)
        rows = {item["path"]: item for item in manifest["files"]}
        expected = {"Bundles/versions.json": self.bundle_versions, "Bundles/a.bundle": self.payloads["Bundles/a.bundle"],
                    STUB: self.stub.read_bytes(), "o": RUNTIME["entry.lua"],
                    **{f"StarfallStandalone/lua/{name}": data for name, data in RUNTIME.items() if name != "entry.lua"}}
        self.assertEqual(len(rows), len(manifest["files"]))
        self.assertEqual(len({item["asset"] for item in rows.values()}), len(rows))
        self.assertEqual(list(rows), sorted(expected))
        for name, data in expected.items():
            asset = f"offline/{name}" if name.startswith("Bundles/") else f"offline/runtime/{name.split('/')[-1]}"
            self.assertEqual(rows[name], {"path": name, "asset": asset, "sha256": digest(data), "size": len(data)})

    def test_reordering_stage_rows_keeps_release_id_while_actual_payload_change_updates_it(self):
        self.build(plan_only=True)
        initial = self.manifest.read_bytes()
        self.stage_rows.reverse()
        self.write_stage_manifest()
        self.build(plan_only=True)
        self.assertEqual(initial, self.manifest.read_bytes())
        self.stub.write_bytes(b"changed offline stub")
        self.build(plan_only=True)
        self.assertNotEqual(json.loads(initial)["releaseId"], json.loads(self.manifest.read_bytes())["releaseId"])

    def test_release_id_covers_seed_dex_and_abi_specific_library_content(self):
        self.build(plan_only=True)
        initial = json.loads(self.manifest.read_bytes())
        seed = json.loads(self.seed.read_bytes())
        seed["actor"]["name"] = "测试玩家"
        self.seed.write_bytes(json.dumps(seed).encode("utf-8"))
        self.build(plan_only=True)
        seeded = json.loads(self.manifest.read_bytes())
        with self.subTest(payload="seed"):
            self.assertEqual(initial["files"], seeded["files"])
            self.assertNotEqual(initial["releaseId"], seeded["releaseId"])
        with self.native["arm64-v8a"].open("ab") as library:
            library.write(b"native fixture marker")
        self.build(plan_only=True)
        native = json.loads(self.manifest.read_bytes())
        with self.subTest(payload="native host"):
            self.assertEqual(initial["files"], native["files"])
            self.assertNotEqual(seeded["releaseId"], native["releaseId"])
        source_file = b"NativeBootstrap.java\0"
        self.assertIn(source_file, self.plugin_data)
        self.dex.write_bytes(checksum_dex(bytearray(self.plugin_data.replace(source_file, b"NativeBootstrap.javb\0"))))
        self.build(plan_only=True)
        plugin = json.loads(self.manifest.read_bytes())
        with self.subTest(payload="host DEX"):
            self.assertEqual(initial["files"], plugin["files"])
            self.assertNotEqual(native["releaseId"], plugin["releaseId"])

    def test_rejects_native_library_with_wrong_abi_export_or_nodelete(self):
        valid = self.native_data["arm64-v8a"]
        flags = struct.pack("<QQ", 0x6FFFFFFB, 9)
        self.assertIn(flags, valid)
        for defect, data in (
            ("ABI", self.native_data["armeabi-v7a"]),
            ("ANativeActivity_onCreate", valid.replace(b"ANativeActivity_onCreate\0", b"ANativeActivity_onCreatX\0")),
            ("NODELETE", valid.replace(flags, struct.pack("<QQ", 0x6FFFFFFB, 1))),
        ):
            with self.subTest(defect=defect), self.assertRaisesRegex(ValueError, defect):
                self.native["arm64-v8a"].write_bytes(data)
                self.build(plan_only=True)

    def test_rejects_invalid_or_duplicate_stage_paths_before_payload_access(self):
        initial = self.stage_rows[-1].copy()
        for name in ("Bundles/../PlayerAssets/versions.json", "Bundles/../outside.bundle", "C:/outside.bundle",
                     "Bundles\\a.bundle", "Other/a.bundle", "Bundles/a.bundle", "Bundles/A.bundle"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "stage path|stage entry"):
                self.stage_rows[-1] = {**initial, "path": name}
                self.write_stage_manifest()
                self.build(plan_only=True)

    def test_rejects_missing_stage_payload_and_size_or_md5_disagreement(self):
        self.stage_rows[-1]["size"] += 1
        self.write_stage_manifest()
        with self.assertRaisesRegex(ValueError, "size"):
            self.build(plan_only=True)
        self.stage_rows[-1]["size"] -= 1
        self.stage_rows[-1]["md5"] = "0" * 32
        self.write_stage_manifest()
        with self.assertRaisesRegex(ValueError, "MD5"):
            self.build(plan_only=True)
        (self.stage / STUB).unlink()
        with self.assertRaisesRegex(ValueError, "missing|file"):
            self.build(plan_only=True)

    def test_rejects_invalid_source_identity_and_apk_output_alias(self):
        original = self.source.read_bytes()
        with self.assertRaisesRegex(ValueError, "source APK.*SHA-256"):
            self.build(identity_options={"source_sha256": "0" * 64})
        self.assertFalse(self.output.exists())
        with self.assertRaisesRegex(ValueError, "alias"):
            self.build(output=self.source)
        self.assertEqual(original, self.source.read_bytes())

    def test_reports_cannot_be_written_under_the_apk_file_path(self):
        self.inventory = self.output / "inventory.json"
        with self.assertRaisesRegex(ValueError, "output"):
            self.build()
        self.assertFalse(self.output.exists())

    def test_existing_outputs_survive_an_invalid_report_parent(self):
        self.output.write_bytes(b"previous APK")
        self.inventory.write_bytes(b"previous inventory")
        self.manifest.write_bytes(b"previous manifest")
        previous_manifest = self.manifest
        blocker = self.root / "ordinary-file"
        blocker.write_bytes(b"parent is a file")
        self.manifest = blocker / "nested/manifest.json"

        with self.assertRaisesRegex(ValueError, "output parent"):
            self.build()

        self.assertEqual(self.output.read_bytes(), b"previous APK")
        self.assertEqual(self.inventory.read_bytes(), b"previous inventory")
        self.assertEqual(previous_manifest.read_bytes(), b"previous manifest")

    def test_rejects_source_changed_since_validation(self):
        from tools import build

        plan = build.plan_release(*self.build_inputs())
        with self.source.open("ab") as source:
            source.write(b"source changed after hashing")

        with self.assertRaisesRegex(ValueError, "source APK changed"):
            build.assemble(plan, self.output)
        self.assertFalse(self.output.exists())

    def test_rejects_non_production_or_corrupt_dex(self):
        valid = self.dex.read_bytes()
        for non_host in (b"not-a-dex", valid[:-1] + b"X", host_dex(HOST_CLASSES[0]),
                         host_dex(*HOST_CLASSES, "Lcom/ano/gshell/AnoApplication;"),
                         host_dex(*HOST_CLASSES, "Landroid/app/Activity;"),
                         host_dex(*HOST_CLASSES, "Ldev/fallstar/standalone/BootActivity;")):
            with self.subTest(size=len(non_host)), self.assertRaisesRegex(ValueError, "DEX"):
                self.dex.write_bytes(non_host)
                self.build(plan_only=True)

    def test_rejects_dex_when_native_bootstrap_does_not_expose_start(self):
        symbol = b"\x05start\0"
        self.assertIn(symbol, self.plugin_data)
        altered = self.plugin_data.replace(symbol, b"\x05starr\0")
        self.dex.write_bytes(checksum_dex(bytearray(altered)))
        with self.assertRaisesRegex(ValueError, "NativeBootstrap.start"):
            self.build(plan_only=True)

    def test_rejects_invalid_dex_map_with_valid_checksum(self):
        valid = host_dex(*HOST_CLASSES)
        offset, = struct.unpack_from("<I", valid, 52)
        mutations = [
            (52, 0),
            (52, offset + 1),
            (offset, 0xFFFFFFFF),
            (offset + 4 + 3 * 12 + 4, len(HOST_CLASSES) - 1),
            (offset + 4 + 4 * 12 + 8, len(valid)),
            (offset + 4 + 5 * 12, 0x2002),
        ]
        for field, value in mutations:
            with self.subTest(field=field, value=value), self.assertRaisesRegex(ValueError, "DEX map"):
                changed = bytearray(valid)
                struct.pack_into("<I", changed, field, value)
                self.dex.write_bytes(checksum_dex(changed))
                self.build(plan_only=True)

    def test_rejects_seed_without_local_identity_or_valid_schema(self):
        seed = json.loads(self.seed.read_bytes())
        for invalid in (b"{", b'{"schema":1,"schema":1}', b'[]', json.dumps({**seed, "schema": True}).encode(),
                        json.dumps({**seed, "actor": {**seed["actor"], "openId": "copied-profile"}}).encode()):
            with self.subTest(data=invalid[:50]), self.assertRaisesRegex(ValueError, "seed"):
                self.seed.write_bytes(invalid)
                self.build(plan_only=True)

    def test_rejects_seed_encoding_and_fields_the_lua_consumer_cannot_use(self):
        seed = json.loads(self.seed.read_bytes())
        for invalid in (json.dumps(seed).encode("utf-16"), json.dumps({**seed, "cards": []}).encode(),
                        json.dumps({**seed, "scenes": [{}]}).encode(),
                        json.dumps({**seed, "actor": {**seed["actor"], "createStamp": 1 << 100}}).encode()):
            with self.subTest(data=invalid[:50]), self.assertRaisesRegex(ValueError, "seed"):
                self.seed.write_bytes(invalid)
                self.build(plan_only=True)

    def test_apk_disables_sdk_terms_and_removes_unused_permissions(self):
        self.build()
        with zipfile.ZipFile(self.output) as archive:
            elements = read_binary_elements(archive.read(apk.MANIFEST))
            permissions = {attrs["name"] for _, tag, attrs in elements if tag == "uses-permission"}
            with self.subTest(setting="permissions"):
                self.assertEqual(permissions, {"android.permission.VIBRATE"})
            expected = self.sdk_config.replace(b'\r\n  "term_method" : "luanch"', b'\r\n  "term_method" : "none"')
            with self.subTest(setting="SDK config bytes"):
                self.assertEqual(archive.read(SDK_CONFIG), expected)

    def test_rejects_invalid_or_unexpected_official_sdk_config(self):
        for config in (b'{"term_method":"none"}', b'{"nested":{"term_method":"luanch"}}',
                       b'{"term_method":"luanch","\\u0074erm_method":"luanch"}',
                       b'{"term_method":"luanch",}', b'{"term_method":"luanch","text":"\xff"}'):
            with self.subTest(config=config), self.assertRaisesRegex(ValueError, "SDK config"):
                self.sdk_config = config
                self.write_source_apk()
                self.build(plan_only=True)

    def test_real_zip_preserves_original_entries_and_matches_installer_manifest(self):
        self.build()
        inventory = json.loads(self.inventory.read_bytes())
        self.assertEqual(inventory["zip32"]["actualBytes"], self.output.stat().st_size)
        self.assertEqual(inventory["zip32"]["estimatedBytes"], self.output.stat().st_size)
        self.assertEqual(inventory["inputs"]["originalApk"]["sha256"], digest(self.source.read_bytes()))
        self.assertEqual(inventory["inputs"]["hostDex"]["sha256"], digest(self.dex.read_bytes()))
        self.assertEqual(inventory["inputs"]["seed"]["sha256"], digest(self.seed.read_bytes()))
        for report in (self.inventory, self.manifest):
            self.assertNotIn("personal-archive", report.read_text(encoding="utf-8"))
            self.assertNotIn(self.root.as_posix(), report.read_text(encoding="utf-8"))
        with zipfile.ZipFile(self.output) as archive, zipfile.ZipFile(self.source) as official:
            manifest = archive.read("assets/offline/manifest.json")
            self.assertEqual(manifest, self.manifest.read_bytes())
            for item in json.loads(manifest)["files"]:
                actual = archive.read(f'assets/{item["asset"]}')
                self.assertEqual(len(actual), item["size"])
                self.assertEqual(digest(actual), item["sha256"])
            self.assertCountEqual([entry["path"] for entry in inventory["apkEntries"]], archive.namelist())
            self.assertEqual(len(set(archive.namelist())), len(archive.namelist()))
            self.assertFalse(any("offline/PlayerAssets/" in path for path in archive.namelist()))
            self.assertNotIn("assets/offline/Bundles/unlisted.bundle", archive.namelist())
            self.assertNotIn("META-INF/OLD.SF", archive.namelist())
            self.assertEqual(archive.read("assets/PlayerAssets/versions.json"), self.player_versions)
            self.assertEqual(archive.read("assets/offline/Bundles/versions.json"), self.bundle_versions)
            self.assertEqual(archive.read("assets/offline/local-seed.json"), self.seed.read_bytes())
            with self.subTest(layout="plugin is an asset and official DEX entries are the only root DEX"):
                self.assertNotIn("classes7.dex", archive.namelist())
                self.assertEqual(archive.read(HOST_ASSET), self.dex.read_bytes())
                self.assertEqual(inventory["inputs"]["hostDex"]["apkPath"], HOST_ASSET)
                self.assertNotIn("offline/host.dex", {item["asset"] for item in inventory["installedFiles"]})
            with self.subTest(layout="native bootstrap libraries match both supplied ABIs"):
                for abi, data in self.native_data.items():
                    self.assertEqual(archive.read(f"lib/{abi}/{NATIVE_FILENAME}"), data)
                    self.assertEqual(inventory["inputs"]["nativeLibraries"][abi]["sha256"], digest(data))
            self.assertEqual(archive.read(apk.PLAYERASSETS), self.player_config.replace(b"true", b"false"))
            preserved = self.old_dex_files + ORIGINAL_NATIVE + ["assets/PlayerAssets/versions.json",
                                                               "assets/PlayerAssets/playerassets.assets"]
            for name in preserved:
                self.assertEqual(compressed_payload(self.source, official.getinfo(name)),
                                 compressed_payload(self.output, archive.getinfo(name)))
            self.assertEqual(inventory["preservedCompressedSha256"], {
                name: digest(compressed_payload(self.source, official.getinfo(name)))
                for name in self.old_dex_files + ORIGINAL_NATIVE
            })
            elements = read_binary_elements(archive.read(apk.MANIFEST))
            self.assertIn(((), "manifest", {"package": NEW_PACKAGE}), elements)
            with self.subTest(layout="official application and framework native launcher"):
                app = next(attrs for _, tag, attrs in elements if tag == "application")
                self.assertEqual(app, {"label": "星落单机版", "name": "com.ano.gshell.AnoApplication"})
                launcher = "android.app.NativeActivity"
                launchers = [parents[-2] for parents, tag, attrs in elements if tag == "category"
                             and attrs.get("name") == "android.intent.category.LAUNCHER"]
                self.assertEqual(launchers, [launcher])
                activity = next(attrs for _, tag, attrs in elements if tag == "activity" and attrs.get("name") == launcher)
                self.assertEqual(activity["screenOrientation"], 0)
                self.assertTrue(activity["exported"])
                self.assertIn(("manifest", "com.ano.gshell.AnoApplication", launcher),
                              [parents for parents, tag, attrs in elements if tag == "meta-data"
                               and attrs == {"name": "android.app.lib_name", "value": "starfall_bootstrap"}])
            self.assertFalse(any(a.get("name") == "android.permission.INTERNET" for _, _, a in elements))
            table = archive.read(apk.RESOURCE_TABLE)
            self.assertEqual(table[self.package_offset + 12:self.package_offset + 268].decode("utf-16-le").strip("\0"),
                             NEW_PACKAGE)


if __name__ == "__main__":
    unittest.main()
