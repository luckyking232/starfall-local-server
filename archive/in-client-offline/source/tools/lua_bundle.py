from __future__ import annotations

import argparse
import copy
import hashlib
import json
import subprocess
from pathlib import Path

import UnityPy

from tools.resource_mirror import DECRYPT_KEY


def split_prefix(raw: bytes) -> tuple[bytes, bytes]:
    offset = raw.find(b"UnityFS")
    if offset < 0:
        raise ValueError("Bundle 缺少 UnityFS 文件头")
    return raw[:offset], raw[offset:]


def restore_prefix(prefix: bytes, packed: bytes) -> bytes:
    return prefix + packed


def script_to_value(payload: bytes) -> str:
    return payload.decode("utf-8", errors="surrogateescape")


def script_from_value(value) -> bytes:
    if isinstance(value, bytes):
        return value
    return str(value).encode("utf-8", errors="surrogateescape")


def load_environment(raw: bytes):
    _prefix, unity = split_prefix(raw)
    UnityPy.set_assetbundle_decrypt_key(DECRYPT_KEY)
    return UnityPy.load(unity)


def compile_lua(source: str, luac_path: Path, work_dir: Path, *, emit_source: bool = True) -> bytes:
    if emit_source:
        return source.encode("utf-8")
    work_dir.mkdir(parents=True, exist_ok=True)
    source_path = work_dir / "input.lua"
    output_path = work_dir / "out.lua"
    source_path.write_text(source, encoding="utf-8")
    subprocess.run([str(luac_path), "-o", str(output_path), str(source_path)], check=True)
    return output_path.read_bytes()


def _text_assets(environment):
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") == "TextAsset":
            yield asset_object


def _asset_bundle(environment):
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") == "AssetBundle":
            return asset_object.read()
    raise ValueError("Bundle 中没有 AssetBundle 容器")


def _find_text_asset(environment, name: str):
    for asset_object in _text_assets(environment):
        asset = asset_object.read()
        if asset.m_Name == name:
            return asset_object, asset
    raise ValueError(f"Bundle 中找不到 {name}")


def replace_text_asset(environment, name: str, payload: bytes):
    _asset_object, asset = _find_text_asset(environment, name)
    asset.m_Script = script_to_value(payload)
    asset.save()
    return asset


def add_text_asset(
    environment,
    *,
    source_name: str,
    new_name: str,
    container_path: str,
    payload: bytes,
    bundle=None,
    save_bundle: bool = True,
):
    source_reader, source_asset = _find_text_asset(environment, source_name)
    if any(asset.read().m_Name == new_name for asset in _text_assets(environment)):
        raise ValueError(f"Bundle 已存在 {new_name}")
    new_path_id = max(source_reader.assets_file.objects) + 1
    new_reader = copy.copy(source_reader)
    new_reader.path_id = new_path_id
    new_asset = copy.copy(source_asset)
    new_asset.object_reader = new_reader
    new_asset.m_Name = new_name
    new_asset.m_Script = script_to_value(payload)
    new_asset.save()
    source_reader.assets_file.objects[new_path_id] = new_reader

    bundle = bundle or _asset_bundle(environment)
    source_key = f"assets/lua/{source_name.lower()}.bytes"
    source_info = next((info for key, info in bundle.m_Container if key == source_key), None)
    if source_info is None:
        raise ValueError(f"AssetBundle 容器中找不到 {source_key}")
    new_info = copy.copy(source_info)
    new_info.asset = copy.copy(source_info.asset)
    new_info.asset.m_PathID = new_path_id
    new_info.preloadIndex = len(bundle.m_PreloadTable)
    new_info.preloadSize = 1
    bundle.m_Container.append((container_path, new_info))
    bundle.m_PreloadTable.append(copy.copy(new_info.asset))
    if save_bundle:
        bundle.save()
    return new_asset


def add_module_set(environment, modules: dict[str, bytes]) -> list[str]:
    added = []
    bundle = _asset_bundle(environment)
    for name in sorted(modules):
        if not name.endswith(".lua") or "/" in name or "\\" in name:
            raise ValueError(f"离线模块名称无效：{name}")
        add_text_asset(
            environment,
            source_name="LoginScriptList.lua",
            new_name=name,
            container_path=f"assets/lua/{name.lower()}.bytes",
            payload=modules[name],
            bundle=bundle,
            save_bundle=False,
        )
        added.append(name)
    bundle.save()
    return added


def save_environment(environment, prefix: bytes, work_dir: Path) -> bytes:
    work_dir.mkdir(parents=True, exist_ok=True)
    environment.save(pack="lz4", out_path=str(work_dir))
    files = [path for path in work_dir.iterdir() if path.is_file()]
    if len(files) != 1:
        raise ValueError(f"重打包输出应为 1 个文件，实际 {len(files)} 个")
    return restore_prefix(prefix, files[0].read_bytes())


def _script_hashes(environment, excluded=()):
    result = {}
    for asset_object in _text_assets(environment):
        asset = asset_object.read()
        if asset.m_Name in excluded:
            continue
        payload = script_from_value(asset.m_Script)
        result[asset.m_Name] = hashlib.sha256(payload).hexdigest()
    return result


def patch_lualogic_bundle(
    original: bytes,
    *,
    login_source: str,
    bootstrap_source: str,
    luac_path: Path,
    work_dir: Path,
    extra_modules: dict[str, str] | None = None,
    emit_source: bool = True,
) -> tuple[bytes, dict]:
    prefix, _unity = split_prefix(original)
    original_environment = load_environment(original)
    original_hashes = _script_hashes(original_environment, excluded={"LoginScriptList.lua"})
    login_bytecode = compile_lua(login_source, luac_path, work_dir / "login", emit_source=emit_source)
    module_sources = {"OfflineBootstrap.lua": bootstrap_source}
    for name, source in (extra_modules or {}).items():
        if name in module_sources:
            raise ValueError(f"离线模块重复：{name}")
        module_sources[name] = source
    module_bytecode = {
        name: compile_lua(source, luac_path, work_dir / "modules" / name.removesuffix(".lua"), emit_source=emit_source)
        for name, source in module_sources.items()
    }

    original_bundle = _asset_bundle(original_environment)
    original_container_count = len(original_bundle.m_Container)
    original_preload_count = len(original_bundle.m_PreloadTable)
    environment = load_environment(original)
    replace_text_asset(environment, "LoginScriptList.lua", login_bytecode)
    added = add_module_set(environment, module_bytecode)
    patched = save_environment(environment, prefix, work_dir / "repack")

    check = load_environment(patched)
    excluded = {"LoginScriptList.lua", *added}
    if _script_hashes(check, excluded=excluded) != original_hashes:
        raise ValueError("回读校验失败：有原 Lua 资产发生意外变化")
    login_check = _find_text_asset(check, "LoginScriptList.lua")[1]
    if script_from_value(login_check.m_Script) != login_bytecode:
        raise ValueError("LoginScriptList.lua 回读字节码不一致")
    check_bundle = _asset_bundle(check)
    if len(check_bundle.m_Container) != original_container_count + len(added):
        raise ValueError("AssetBundle 容器数量与新增模块不一致")
    if len(check_bundle.m_PreloadTable) != original_preload_count + len(added):
        raise ValueError("AssetBundle preload 数量与新增模块不一致")
    for name in added:
        asset = _find_text_asset(check, name)[1]
        if script_from_value(asset.m_Script) != module_bytecode[name]:
            raise ValueError(f"{name} 回读字节码不一致")
        container_path = f"assets/lua/{name.lower()}.bytes"
        info = next((item for key, item in check_bundle.m_Container if key == container_path), None)
        if info is None:
            raise ValueError(f"{name} 缺少 AssetBundle 容器路径")
        if not 0 <= info.preloadIndex < len(check_bundle.m_PreloadTable):
            raise ValueError(f"{name} preload 索引越界")
        if check_bundle.m_PreloadTable[info.preloadIndex].m_PathID != info.asset.m_PathID:
            raise ValueError(f"{name} preload 指向错误")
    report = {
        "original_bytes": len(original),
        "patched_bytes": len(patched),
        "original_md5": hashlib.md5(original).hexdigest(),
        "patched_md5": hashlib.md5(patched).hexdigest(),
        "original_text_assets": len(original_hashes) + 1,
        "patched_text_assets": len(original_hashes) + 1 + len(added),
        "prefix_bytes": len(prefix),
        "unchanged_original_assets": len(original_hashes),
        "replaced": ["LoginScriptList.lua"],
        "added": added,
        "format": "plaintext" if emit_source else "bytecode",
    }
    return patched, report


def main() -> int:
    parser = argparse.ArgumentParser(description="在原 Lua Bundle 副本中注入离线引导")
    subparsers = parser.add_subparsers(dest="command", required=True)
    patch_parser = subparsers.add_parser("patch")
    patch_parser.add_argument("--input", type=Path, required=True)
    patch_parser.add_argument("--output", type=Path, required=True)
    patch_parser.add_argument("--login-source", type=Path, required=True)
    patch_parser.add_argument("--bootstrap-source", type=Path, required=True)
    patch_parser.add_argument("--luac", type=Path, required=True)
    patch_parser.add_argument("--work-dir", type=Path, required=True)
    patch_parser.add_argument("--module", action="append", default=[], metavar="NAME=PATH")
    args = parser.parse_args()
    if args.command == "patch":
        extra_modules = {}
        for declaration in args.module:
            name, separator, source_path = declaration.partition("=")
            if not separator or not name.endswith(".lua"):
                raise ValueError(f"--module 应为 Name.lua=path：{declaration}")
            extra_modules[name] = Path(source_path).read_text(encoding="utf-8")
        patched, report = patch_lualogic_bundle(
            args.input.read_bytes(),
            login_source=args.login_source.read_text(encoding="utf-8"),
            bootstrap_source=args.bootstrap_source.read_text(encoding="utf-8"),
            luac_path=args.luac,
            work_dir=args.work_dir,
            extra_modules=extra_modules,
        )
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_bytes(patched)
        args.output.with_name(args.output.name + ".report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return 0
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
