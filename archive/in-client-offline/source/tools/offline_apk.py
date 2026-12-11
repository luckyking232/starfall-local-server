from __future__ import annotations

import argparse
import copy
import hashlib
import json
import subprocess
from pathlib import Path
from zipfile import ZipFile

from tools.offline_packager import align_resources_arsc_data
from tools.offline_runtime import validate_original_library

ORIGINAL_FACTORY = "androidx.core.app.CoreComponentFactory"
OFFLINE_FACTORY = "starfall.OfflineComponentFactory"
EXPECTED_ADDITIONS = {"classes7.dex", "lib/arm64-v8a/liboffline.so"}


def configure_decoded(
    decoded_root: Path,
    native_library: Path,
    smali_source: Path,
    *,
    patch_flags: int = 0,
    direct_start: bool = False,
) -> dict:
    decoded_root = Path(decoded_root)
    native_library = Path(native_library)
    smali_source = Path(smali_source)
    if patch_flags not in range(4):
        raise ValueError("当前仅支持补丁开关 0、1、2、3")
    manifest_path = decoded_root / "AndroidManifest.xml"
    manifest = manifest_path.read_text(encoding="utf-8")
    original = f'android:appComponentFactory="{ORIGINAL_FACTORY}"'
    replacement = f'android:appComponentFactory="{OFFLINE_FACTORY}"'
    if manifest.count(original) != 1:
        raise ValueError("Manifest 中没有唯一的原 AndroidX ComponentFactory")
    manifest_path.write_text(manifest.replace(original, replacement), encoding="utf-8")
    destination_smali = decoded_root / "smali_classes7"
    if destination_smali.exists():
        raise ValueError("目标 smali_classes7 已存在，拒绝混入旧构建")
    for source in sorted(smali_source.rglob("*.smali")):
        relative = source.relative_to(smali_source)
        target = destination_smali / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        text = source.read_text(encoding="utf-8")
        text = text.replace("@PATCH_FLAGS@", hex(patch_flags))
        text = text.replace("@DIRECT_START@", "1" if direct_start else "0")
        target.write_text(text, encoding="utf-8")
    native_target = decoded_root / "lib/arm64-v8a/liboffline.so"
    native_target.parent.mkdir(parents=True, exist_ok=True)
    native_target.write_bytes(native_library.read_bytes())
    return {
        "factory": OFFLINE_FACTORY,
        "patch_flags": patch_flags,
        "direct_start": direct_start,
        "smali_files": len(list(smali_source.rglob("*.smali"))),
    }


def _signature_file(name: str) -> bool:
    return name == "META-INF/MANIFEST.MF" or (
        name.startswith("META-INF/") and name.endswith((".RSA", ".DSA", ".EC", ".SF"))
    )


def _entry_digest(archive: ZipFile, name: str) -> str:
    digest = hashlib.sha256()
    with archive.open(name) as source:
        while chunk := source.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def verify_runtime_apk(base_apk: Path, output_apk: Path) -> dict:
    with ZipFile(base_apk) as base, ZipFile(output_apk) as output:
        output_names = output.namelist()
        if len(output_names) != len(set(output_names)):
            raise ValueError("输出 APK 含重复 ZIP 文件")
        base_names = {name for name in base.namelist() if not _signature_file(name)}
        output_non_signatures = {name for name in output_names if not _signature_file(name)}
        removed_signatures = sorted(name for name in base.namelist() if _signature_file(name))
        missing = sorted(base_names - output_non_signatures)
        added = sorted(output_non_signatures - base_names)
        if missing:
            raise ValueError(f"APK 缺少原文件：{missing[:10]}")
        if set(added) != EXPECTED_ADDITIONS:
            raise ValueError(f"APK 新增文件不符合预期：{added}")
        unchanged = []
        changed = []
        for name in sorted(base_names):
            if _entry_digest(base, name) == _entry_digest(output, name):
                unchanged.append(name)
            else:
                changed.append(name)
        if changed != ["AndroidManifest.xml"]:
            raise ValueError(f"原文件发生非预期变化：{changed}")
        return {
            "added": added,
            "changed": changed,
            "unchanged": unchanged,
            "removed_signature_files": removed_signatures,
        }


def _java_command(java: Path, apktool: Path, *arguments: str) -> list[str]:
    return [str(java), "-jar", str(apktool), *arguments]


def _run(command: list[str]) -> None:
    subprocess.run(command, check=True)


def sign_with_password_files(
    apksigner: Path,
    apk: Path,
    keystore: Path,
    store_password_file: Path,
    key_password_file: Path,
) -> None:
    arguments = [
        str(apksigner), "sign",
        "--ks", str(keystore),
        "--ks-pass", f"file:{store_password_file}",
        "--key-pass", f"file:{key_password_file}",
        str(apk),
    ]
    if apksigner.suffix.lower() == ".bat":
        _run(["cmd.exe", "/d", "/s", "/c", subprocess.list2cmdline(arguments)])
    else:
        _run(arguments)


def main() -> int:
    parser = argparse.ArgumentParser(description="构建保留原文件的小 APK 与外置加载入口")
    subparsers = parser.add_subparsers(dest="command", required=True)
    build = subparsers.add_parser("build")
    build.add_argument("--base-apk", type=Path, required=True)
    build.add_argument("--work-dir", type=Path, required=True)
    build.add_argument("--output", type=Path, required=True)
    build.add_argument("--native-library", type=Path, required=True)
    build.add_argument("--smali-source", type=Path, default=Path("patches/android/smali"))
    build.add_argument("--patch-flags", type=int, default=0)
    build.add_argument("--direct-start", action="store_true")
    build.add_argument("--java", type=Path, required=True)
    build.add_argument("--apktool", type=Path, required=True)
    build.add_argument("--apksigner", type=Path, required=True)
    build.add_argument("--keystore", type=Path, required=True)
    build.add_argument("--store-password-file", type=Path, required=True)
    build.add_argument("--key-password-file", type=Path, required=True)
    verify = subparsers.add_parser("verify")
    verify.add_argument("base_apk", type=Path)
    verify.add_argument("output_apk", type=Path)
    args = parser.parse_args()
    if args.command == "verify":
        report = verify_runtime_apk(args.base_apk, args.output_apk)
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return 0
    if args.base_apk.resolve() == args.output.resolve():
        raise ValueError("输出 APK 不能覆盖原 APK")
    decoded = args.work_dir / "decoded"
    if decoded.exists():
        raise ValueError("工作目录已有 decoded，请使用新的独立构建目录")
    args.work_dir.mkdir(parents=True, exist_ok=True)
    framework = args.work_dir / "framework"
    _run(_java_command(args.java, args.apktool, "d", "-f", "-p", str(framework), "-o", str(decoded), str(args.base_apk)))
    library_report = validate_original_library(decoded / "lib/arm64-v8a/libil2cpp.so")
    configuration = configure_decoded(
        decoded,
        args.native_library,
        args.smali_source,
        patch_flags=args.patch_flags,
        direct_start=args.direct_start,
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    _run(_java_command(args.java, args.apktool, "b", "-f", "-p", str(framework), "-o", str(args.output), str(decoded)))
    align_resources_arsc_data(args.output)
    report = verify_runtime_apk(args.base_apk, args.output)
    sign_with_password_files(
        args.apksigner,
        args.output,
        args.keystore,
        args.store_password_file,
        args.key_password_file,
    )
    _run([str(args.apksigner), "verify", "--verbose", str(args.output)] if args.apksigner.suffix.lower() != ".bat" else [
        "cmd.exe", "/d", "/s", "/c", subprocess.list2cmdline([str(args.apksigner), "verify", "--verbose", str(args.output)])
    ])
    print(json.dumps({"configuration": configuration, "apk": str(args.output), "report": report}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
