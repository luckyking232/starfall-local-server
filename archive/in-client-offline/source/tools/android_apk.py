from __future__ import annotations

import argparse
import copy
import json
import os
import re
import subprocess
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

ORIGINAL_PACKAGE = "cn.haoplay.game.and.elpis"
DEFAULT_PACKAGE = "cn.haoplay.game.and.elpis.offline"


def create_original_apk(base_zip: Path, output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(base_zip) as source, ZipFile(output, "w") as target:
        for info in source.infolist():
            parts = PurePosixPath(info.filename).parts
            if not parts or parts[0] != "base" or len(parts) == 1:
                continue
            copied = copy.copy(info)
            copied.filename = str(PurePosixPath(*parts[1:]))
            target.writestr(copied, source.read(info))


def _replace_android_attribute(text: str, name: str, value: str) -> str:
    pattern = rf'android:{re.escape(name)}="[^"]*"'
    replacement = f'android:{name}="{value}"'
    if re.search(pattern, text):
        return re.sub(pattern, replacement, text)
    return text.replace("<application ", f'<application {replacement} ', 1)


def patch_manifest(manifest: Path, package: str) -> None:
    text = manifest.read_text(encoding="utf-8")
    text, count = re.subn(r'package="[^"]+"', f'package="{package}"', text, count=1)
    if count != 1:
        raise ValueError("AndroidManifest.xml 中没有唯一 package 属性")
    application = re.search(r"<application\b[^>]*>", text, flags=re.DOTALL)
    if application is None:
        raise ValueError("AndroidManifest.xml 中没有 application 节点")
    original = application.group(0)
    updated = _replace_android_attribute(original, "networkSecurityConfig", "@xml/network_security_config")
    updated = _replace_android_attribute(updated, "usesCleartextTraffic", "false")
    text = text[:application.start()] + updated + text[application.end():]
    manifest.write_text(text, encoding="utf-8")


def write_network_security_config(decoded_root: Path) -> None:
    target = decoded_root / "res" / "xml" / "network_security_config.xml"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<network-security-config>\n'
        '    <domain-config cleartextTrafficPermitted="true">\n'
        '        <domain includeSubdomains="false">127.0.0.1</domain>\n'
        '        <domain includeSubdomains="false">localhost</domain>\n'
        '    </domain-config>\n'
        '</network-security-config>\n',
        encoding="utf-8",
    )


def update_playerassets_urls(decoded_root: Path, local_origin: str) -> None:
    target = decoded_root / "assets" / "PlayerAssets" / "playerassets.json"
    data = json.loads(target.read_text(encoding="utf-8"))
    origin = local_origin.rstrip("/")
    data["updateInfoURL"] = f"{origin}/Android/UpdateInfo/updateinfo.json"
    data["downloadURL"] = f"{origin}/Android/Bundles/"
    target.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def deduplicate_apktool_unknown(decoded_root: Path) -> dict:
    unknown = decoded_root / "unknown"
    if not unknown.is_dir():
        return {"removed": 0, "files": []}
    removed = []
    for path in sorted(unknown.rglob("*")):
        if not path.is_file():
            continue
        relative = path.relative_to(unknown)
        counterpart = decoded_root / relative
        if not counterpart.is_file():
            continue
        relative_text = relative.as_posix()
        if relative.parts[0] == "res":
            reason = "rebuilt_resource"
        elif path.read_bytes() == counterpart.read_bytes():
            reason = "identical"
        elif relative_text == "assets/PlayerAssets/playerassets.json":
            reason = "modified_asset"
        else:
            raise ValueError(f"未知文件与解码产物内容冲突：unknown/{relative_text}")
        path.unlink()
        removed.append({"file": relative_text, "reason": reason})
    return {"removed": len(removed), "files": removed}


def prepare_decoded_directory(decoded_root: Path, *, package: str, local_origin: str) -> None:
    patch_manifest(decoded_root / "AndroidManifest.xml", package)
    write_network_security_config(decoded_root)
    update_playerassets_urls(decoded_root, local_origin)
    deduplicate_apktool_unknown(decoded_root)


def _run(command: list[str]) -> None:
    subprocess.run(command, check=True)


def decode_apk(apktool: Path, apk: Path, output: Path) -> None:
    _run(["java", "-jar", str(apktool), "d", "-f", "-o", str(output), str(apk)])


def assemble_apk(apktool: Path, decoded_root: Path, output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    _run(["java", "-jar", str(apktool), "b", "-f", "-o", str(output), str(decoded_root)])


def ensure_resources_arsc_uncompressed(apk: Path) -> None:
    from zipfile import ZIP_STORED

    temporary = apk.with_name(apk.name + ".tmp")
    with ZipFile(apk) as source, ZipFile(temporary, "w") as target:
        for info in source.infolist():
            copied = copy.copy(info)
            if copied.filename == "resources.arsc":
                copied.compress_type = ZIP_STORED
            target.writestr(copied, source.read(info))
    os.replace(temporary, apk)


def align_apk(zipalign: Path, source: Path, output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    _run([str(zipalign), "-f", "4", str(source), str(output)])


def sign_apk(apksigner: Path, apk: Path, keystore: Path) -> None:
    if not os.environ.get("OFFLINE_KEY_PASSWORD"):
        raise ValueError("签名需要 OFFLINE_KEY_PASSWORD 环境变量")
    _run([
        str(apksigner), "sign",
        "--ks", str(keystore),
        "--ks-pass", "env:OFFLINE_KEY_PASSWORD",
        "--key-pass", "env:OFFLINE_KEY_PASSWORD",
        str(apk),
    ])


def verify_apk(aapt: Path, apksigner: Path, apk: Path, *, expected_package: str) -> dict:
    badging = subprocess.run([str(aapt), "dump", "badging", str(apk)], check=True, capture_output=True, text=True).stdout
    first_line = badging.splitlines()[0]
    if f"package: name='{expected_package}'" not in first_line:
        raise ValueError(f"APK 包名验收失败：{first_line}")
    _run([str(apksigner), "verify", "--verbose", str(apk)])
    return {"package": expected_package, "badging": first_line, "signature_verified": True}


def main() -> int:
    parser = argparse.ArgumentParser(description="构建《星落》独立研究 APK")
    subparsers = parser.add_subparsers(dest="command", required=True)
    build = subparsers.add_parser("build")
    build.add_argument("--base-zip", type=Path, required=True)
    build.add_argument("--work-dir", type=Path, required=True)
    build.add_argument("--output", type=Path, required=True)
    build.add_argument("--apktool", type=Path, required=True)
    build.add_argument("--aapt", type=Path, required=True)
    build.add_argument("--zipalign", type=Path, required=True)
    build.add_argument("--apksigner", type=Path, required=True)
    build.add_argument("--package", default=DEFAULT_PACKAGE)
    build.add_argument("--local-origin", default="http://127.0.0.1:18080")
    build.add_argument("--keystore", type=Path)
    verify = subparsers.add_parser("verify")
    verify.add_argument("--apk", type=Path, required=True)
    verify.add_argument("--aapt", type=Path, required=True)
    verify.add_argument("--apksigner", type=Path, required=True)
    verify.add_argument("--package", default=DEFAULT_PACKAGE)
    args = parser.parse_args()
    if args.command == "verify":
        print(json.dumps(verify_apk(args.aapt, args.apksigner, args.apk, expected_package=args.package), ensure_ascii=False, indent=2))
        return 0
    args.work_dir.mkdir(parents=True, exist_ok=True)
    original = args.work_dir / "base-original.apk"
    decoded = args.work_dir / "decoded"
    unsigned = args.work_dir / "unsigned.apk"
    create_original_apk(args.base_zip, original)
    decode_apk(args.apktool, original, decoded)
    prepare_decoded_directory(decoded, package=args.package, local_origin=args.local_origin)
    assemble_apk(args.apktool, decoded, unsigned)
    ensure_resources_arsc_uncompressed(unsigned)
    align_apk(args.zipalign, unsigned, args.output)
    if args.keystore is not None:
        sign_apk(args.apksigner, args.output, args.keystore)
    print(json.dumps({"apk": str(args.output), "package": args.package, "signed": args.keystore is not None}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
