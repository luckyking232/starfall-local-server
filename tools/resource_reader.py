"""Local UnityCN catalog and Lua TextAsset readers.

The catalog reader comes from the original resource_mirror.py. The raw Lua
reader comes from lua_bundle.py.
"""

from __future__ import annotations

from dataclasses import dataclass
import hashlib

import UnityPy


DECRYPT_KEY = b"yunguihaowan1234"


@dataclass(frozen=True)
class BundleInfo:
    category: str
    name: str
    hash: str
    size: int
    deps: tuple[int, ...] = ()


@dataclass(frozen=True)
class CatalogInfo:
    bundles: tuple[BundleInfo, ...]
    asset_count: int


def read_catalog_bytes(data: bytes, category: str) -> CatalogInfo:
    UnityPy.set_assetbundle_decrypt_key(DECRYPT_KEY)
    environment = UnityPy.load(data)
    catalog = None
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") != "AssetBundle":
            continue
        bundle = asset_object.read()
        for _container_name, asset_info in getattr(bundle, "m_Container", ()):
            pointer = getattr(asset_info, "asset", None)
            candidate = pointer.read() if pointer is not None else None
            if hasattr(candidate, "bundles") and hasattr(candidate, "assets"):
                catalog = candidate
                break
        if catalog is not None:
            break
    if catalog is None:
        raise ValueError(f"{category} 清单中未找到资源目录对象")
    bundles = tuple(
        BundleInfo(
            category=category,
            name=str(getattr(item, "name", "")),
            hash=str(getattr(item, "hash", "")),
            size=int(getattr(item, "size", 0) or 0),
            deps=tuple(int(dep) for dep in getattr(item, "deps", ()) if int(dep) >= 0),
        )
        for item in getattr(catalog, "bundles", ())
    )
    return CatalogInfo(bundles=bundles, asset_count=len(getattr(catalog, "assets", ())))


def split_prefix(raw: bytes) -> tuple[bytes, bytes]:
    offset = raw.find(b"UnityFS")
    if offset < 0:
        raise ValueError("Bundle 缺少 UnityFS 文件头")
    return raw[:offset], raw[offset:]


def script_from_value(value) -> bytes:
    if isinstance(value, bytes):
        return value
    return str(value).encode("utf-8", errors="surrogateescape")


def load_environment(raw: bytes):
    _prefix, unity = split_prefix(raw)
    UnityPy.set_assetbundle_decrypt_key(DECRYPT_KEY)
    return UnityPy.load(unity)


def _text_assets(environment):
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") == "TextAsset":
            yield asset_object


def _find_text_asset(environment, name: str):
    for asset_object in _text_assets(environment):
        asset = asset_object.read()
        if asset.m_Name == name:
            return asset_object, asset
    raise ValueError(f"Bundle 中找不到 {name}")


def _script_hashes(environment, excluded=()):
    result = {}
    for asset_object in _text_assets(environment):
        asset = asset_object.read()
        if asset.m_Name in excluded:
            continue
        payload = script_from_value(asset.m_Script)
        result[asset.m_Name] = hashlib.sha256(payload).hexdigest()
    return result
