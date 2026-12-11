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
EXTRA_ANDROID_ATTRS = {"value": 0x01010024, "scheme": 0x01010027, "host": 0x01010028}


class NativeManifest(apk.BinaryManifest):
    def attr_index(self, name: str) -> int:
        if name not in EXTRA_ANDROID_ATTRS:
            return super().attr_index(name)
        resource_id = EXTRA_ANDROID_ATTRS[name]
        if resource_id in self.resources:
            return self.resources.index(resource_id)
        index = self.pool.intern(name)
        if index < len(self.resources) and self.resources[index]:
            raise ValueError(f"binary XML Android attribute {name!r} has a conflicting resource ID")
        self.resources.extend([0] * max(0, index + 1 - len(self.resources)))
        self.resources[index] = resource_id
        return index

    def element_with_extended_attributes(self, tag: str, **attributes: str) -> tuple[bytes, bytes]:
        start, end = self.element(tag)
        _, header_size, _ = apk.chunk_header(start)
        resource_ids = apk.ANDROID_ATTRS | EXTRA_ANDROID_ATTRS
        node = bytearray(start)
        for name in sorted(attributes, key=resource_ids.__getitem__):
            node.extend(self.android_attribute(name, attributes[name]))
        struct.pack_into("<I", node, 4, len(node))
        struct.pack_into("<H", node, header_size + 12, len(attributes))
        return bytes(node), end

    def recovery_filter(self, package_name: str) -> list[bytes]:
        filter_, end_filter = self.element("intent-filter")
        action = self.element("action", name="android.intent.action.VIEW")
        default = self.element("category", name="android.intent.category.DEFAULT")
        browsable = self.element("category", name="android.intent.category.BROWSABLE")
        route = self.element_with_extended_attributes("data", scheme=package_name, host="bootstrap")
        return [filter_, *action, *default, *browsable, *route, end_filter]

    def native_launcher(self, package_name: str) -> list[bytes]:
        activity = self.launcher_chunks(NATIVE_ACTIVITY)
        metadata = self.element_with_extended_attributes("meta-data", name="android.app.lib_name", value=NATIVE_LIBRARY)
        return [*activity[:-1], *self.recovery_filter(package_name), *metadata, activity[-1]]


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
    launcher = manifest.native_launcher(package_name)
    manifest.chunks = [
        chunk
        for index, node in enumerate(manifest.chunks) if index not in removed
        for chunk in ([*launcher, node] if index == application_end else [node])
    ]
    return manifest.encode()
