"""Compile the standalone host plugin DEX and optionally an isolated bridge test APK."""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile

if __package__:
    from .toolchain import java_command
else:
    from toolchain import java_command


ROOT = Path(__file__).resolve().parents[1]
MIN_SDK = "22"
TEST_KEY_PASSWORD = "starfall-host-test"
TEST_KEY_ALIAS = "host-test"


def run(*arguments: str | Path) -> None:
    subprocess.run([str(argument) for argument in arguments], cwd=ROOT, check=True)


def android_sdk() -> Path | None:
    configured = os.environ.get("STARFALL_ANDROID_SDK") or os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    return Path(configured).resolve() if configured else None


def require_android_sdk() -> Path:
    sdk = android_sdk()
    if sdk is None:
        raise ValueError("Set STARFALL_ANDROID_SDK or ANDROID_HOME to an Android SDK installation.")
    return sdk


def sdk_executable(tools: Path, name: str) -> Path:
    return tools / (name + ".exe" if os.name == "nt" else name)


def javac(android: Path, destination: Path, source: Path, *dependencies: Path) -> list[Path]:
    destination.mkdir()
    java_sources = sorted(source.rglob("*.java"))
    if not java_sources:
        raise ValueError(f"no Java sources in {source}")
    classpath = os.pathsep.join(str(path) for path in (android, *dependencies))
    run(java_command("javac"), "--release", "8", "-encoding", "UTF-8", "-classpath", classpath,
        "-d", destination, *java_sources)
    return sorted(destination.rglob("*.class"))


def dex(tools: Path, android: Path, destination: Path, classes: list[Path]) -> Path:
    destination.mkdir()
    run(java_command("java"), "-cp", tools / "lib/d8.jar", "com.android.tools.r8.D8",
        "--release", "--min-api", MIN_SDK, "--lib", android,
        "--output", destination, *classes)
    files = list(destination.glob("*.dex"))
    if [file.name for file in files] != ["classes.dex"]:
        raise ValueError(f"expected one classes.dex in {destination}")
    return files[0]


def build_test_apk(
    tools: Path, android: Path, work: Path, output: Path, classes: list[Path], host: Path,
) -> None:
    test_root = ROOT / "host/tests/android"
    test_classes = javac(android, work / "test-classes", test_root, host)
    test_dex = dex(tools, android, work / "test-dex", classes + test_classes)
    with tempfile.TemporaryDirectory(prefix="host-test-build-", dir=output.parent) as directory:
        build = Path(directory)
        unsigned, aligned, signed = (build / name for name in ("unsigned.apk", "aligned.apk", "signed.apk"))
        run(sdk_executable(tools, "aapt2"), "link", "-I", android, "--manifest", test_root / "AndroidManifest.xml",
            "-o", unsigned)
        with zipfile.ZipFile(unsigned, "a") as archive:
            archive.write(test_dex, "classes.dex")
            # Use the same slash-separated asset name in both ZIP headers on Windows.
            seed_asset = "assets/offline/local-seed.json"
            archive.write(test_root / seed_asset, seed_asset)
        run(sdk_executable(tools, "zipalign"), "-f", "4", unsigned, aligned)
        keystore = output.parent / "host-test.p12"
        if not keystore.exists():
            temporary_key = build / "host-test.p12"
            run(java_command("keytool"), "-genkeypair", "-keystore", temporary_key, "-storetype", "PKCS12",
                "-storepass", TEST_KEY_PASSWORD, "-alias", TEST_KEY_ALIAS, "-dname", "CN=Starfall isolated host test",
                "-keyalg", "RSA", "-keysize", "2048", "-validity", "3650")
            os.replace(temporary_key, keystore)
        signer = tools / "lib/apksigner.jar"
        java = java_command("java")
        run(java, "-jar", signer, "sign", "--ks", keystore, "--ks-key-alias", TEST_KEY_ALIAS,
            "--ks-pass", f"pass:{TEST_KEY_PASSWORD}", "--out", signed, aligned)
        run(java, "-jar", signer, "verify", signed)
        os.replace(signed, output)


def build(sdk: Path, output: Path, test_output: Path | None) -> None:
    android = sdk / "platforms/android-35/android.jar"
    tools = sdk / "build-tools/35.0.0"
    if output.suffix != ".dex" or (test_output is not None and test_output.suffix != ".apk"):
        raise ValueError("build outputs must use .dex and .apk respectively")
    output.parent.mkdir(parents=True, exist_ok=True)
    if test_output:
        test_output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="host-build-", dir=output.parent) as directory:
        work = Path(directory)
        host = work / "host"
        classes = javac(android, host, ROOT / "host/src")
        production = dex(tools, android, work / "dex", classes)
        if test_output:
            build_test_apk(tools, android, work, test_output, classes, host)
        os.replace(production, output)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", type=Path, help="Android SDK root (defaults to STARFALL_ANDROID_SDK or ANDROID_HOME)")
    parser.add_argument("--output", type=Path, default=ROOT / ".local/host/classes.dex")
    parser.add_argument("--test-output", type=Path)
    args = parser.parse_args()
    try:
        test_output = args.test_output.resolve() if args.test_output is not None else None
        sdk = args.sdk.resolve() if args.sdk is not None else require_android_sdk()
        build(sdk, args.output.resolve(), test_output)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")
    print(f"Wrote {args.output}")
    if args.test_output:
        print(f"Wrote {args.test_output}")


if __name__ == "__main__":
    main()
