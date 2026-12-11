"""Configure the platform NativeActivity launcher without changing original app classes."""

from __future__ import annotations

import struct

if __package__:
    from . import package_apk as apk
else:
    import package_apk as apk


NATIVE_ACTIVITY = "android.app.NativeActivity"
NATIVE_LIBRARY = "starfall_bootstrap"
REMOVE_PERMISSIONS = {"android.permission.INTERNET", "android.permission.READ_PHONE_STATE"}
ANDROID_VALUE_ATTRIBUTE = 0x01010024


class NativeManifest(apk.BinaryManifest):
    def attr_index(self, name: str) -> int:
        if name != "value":
            return super().attr_index(name)
        if ANDROID_VALUE_ATTRIBUTE in self.resources:
            return self.resources.index(ANDROID_VALUE_ATTRIBUTE)
        index = self.pool.intern(name)
        if index < len(self.resources) and self.resources[index]:
            raise ValueError("binary XML Android attribute 'value' has a conflicting resource ID")
        self.resources.extend([0] * max(0, index + 1 - len(self.resources)))
        self.resources[index] = ANDROID_VALUE_ATTRIBUTE
        return index

    def native_launcher(self) -> list[bytes]:
        activity = self.launcher_chunks(NATIVE_ACTIVITY)
        metadata, end_metadata = self.element("meta-data", name="android.app.lib_name")
        # android:value follows android:name in resource-ID order.
        metadata = bytearray(metadata + self.android_attribute("value", NATIVE_LIBRARY))
        struct.pack_into("<I", metadata, 4, len(metadata))
        _, header_size, _ = apk.chunk_header(metadata)
        struct.pack_into("<H", metadata, header_size + 12, 2)
        return [*activity[:-1], metadata, end_metadata, activity[-1]]


def rewrite_native_manifest(original_bytes: bytes, package_name: str, label: str) -> bytes:
    identity = apk.rewrite_manifest(original_bytes, package_name, label, remove_permissions=REMOVE_PERMISSIONS)
    manifest = NativeManifest(identity)
    stack: list[tuple[str, int]] = []
    removed = set()
    application_end = None
    for index, node in enumerate(manifest.chunks):
        kind, header, _ = apk.chunk_header(node)
        if kind == apk.START_ELEMENT:
            tag, attributes = manifest.fields(node)
            stack.append((tag, index))
            name = attributes.get((apk.ANDROID, "name"))
            value = manifest.string_at(node, name) if name is not None else None
            if tag in {"activity", "activity-alias"} and value == NATIVE_ACTIVITY:
                raise ValueError("original manifest already declares android.app.NativeActivity")
            if (tag == "category" and value == "android.intent.category.LAUNCHER" and len(stack) == 5
                    and stack[-3][0] in {"activity", "activity-alias"} and stack[-2][0] == "intent-filter"):
                removed.add(index)
        elif kind == apk.END_ELEMENT:
            name = manifest.pool.get(struct.unpack_from("<I", node, header + 4)[0])
            tag, start = stack.pop()
            if name != tag:
                raise ValueError("unbalanced Android manifest")
            if start in removed:
                removed.update(range(start, index + 1))
            if tag == "application":
                application_end = index

    if application_end is None or stack:
        raise ValueError("missing or unbalanced Android application")
    launcher = manifest.native_launcher()
    manifest.chunks = [
        chunk
        for index, node in enumerate(manifest.chunks) if index not in removed
        for chunk in ([*launcher, node] if index == application_end else [node])
    ]
    return manifest.encode()
