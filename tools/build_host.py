"""Compile the standalone Android host DEX and optionally an isolated bridge test APK."""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]
SDK = Path(os.environ.get("STARFALL_ANDROID_SDK", ROOT.parent / "starfall-offline/tools/vendor/android-sdk"))
MIN_SDK = "22"
TEST_KEY_PASSWORD = "starfall-host-test"
TEST_KEY_ALIAS = "host-test"


def run(*arguments: str | Path) -> None:
    subprocess.run([str(argument) for argument in arguments], cwd=ROOT, check=True)


def sdk_executable(tools: Path, name: str) -> Path:
    return tools / (name + ".exe" if os.name == "nt" else name)


def javac(android: Path, destination: Path, source: Path, *dependencies: Path) -> list[Path]:
    destination.mkdir()
    java_sources = sorted(source.rglob("*.java"))
    if not java_sources:
        raise ValueError(f"no Java sources in {source}")
    classpath = os.pathsep.join(str(path) for path in (android, *dependencies))
    run("javac", "--release", "8", "-encoding", "UTF-8", "-classpath", classpath, "-d", destination, *java_sources)
    return sorted(destination.rglob("*.class"))


def dex(
    tools: Path, android: Path, destination: Path, classes: list[Path], *, classpath: Path | None = None,
) -> Path:
    destination.mkdir()
    dependencies = ["--classpath", classpath] if classpath is not None else []
    run("java", "-cp", tools / "lib/d8.jar", "com.android.tools.r8.D8",
        "--release", "--min-api", MIN_SDK, "--lib", android,
        *dependencies, "--output", destination, *classes)
    files = list(destination.glob("*.dex"))
    if [file.name for file in files] != ["classes.dex"]:
        raise ValueError(f"expected one classes.dex in {destination}")
    return files[0]


def build_test_apk(
    tools: Path, android: Path, work: Path, output: Path, classes: list[Path], host: Path, stubs: Path,
) -> None:
    test_root = ROOT / "host/tests/android"
    test_classes = javac(android, work / "test-classes", test_root, host, stubs)
    # The official Application exists in the original DEX and is absent from this test APK.
    test_dex = dex(tools, android, work / "test-dex", classes + test_classes + sorted(stubs.rglob("*.class")))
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
            run("keytool", "-genkeypair", "-keystore", temporary_key, "-storetype", "PKCS12",
                "-storepass", TEST_KEY_PASSWORD, "-alias", TEST_KEY_ALIAS, "-dname", "CN=Starfall isolated host test",
                "-keyalg", "RSA", "-keysize", "2048", "-validity", "3650")
            os.replace(temporary_key, keystore)
        signer = tools / "lib/apksigner.jar"
        run("java", "-jar", signer, "sign", "--ks", keystore, "--ks-key-alias", TEST_KEY_ALIAS,
            "--ks-pass", f"pass:{TEST_KEY_PASSWORD}", "--out", signed, aligned)
        run("java", "-jar", signer, "verify", signed)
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
        stubs, host = work / "stubs", work / "host"
        javac(android, stubs, ROOT / "host/tests/stubs")
        classes = javac(android, host, ROOT / "host/src", stubs)
        production = dex(tools, android, work / "dex", classes, classpath=stubs)
        if test_output:
            build_test_apk(tools, android, work, test_output, classes, host, stubs)
        os.replace(production, output)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", type=Path, default=SDK)
    parser.add_argument("--output", type=Path, default=ROOT / ".local/host/classes.dex")
    parser.add_argument("--test-output", type=Path)
    args = parser.parse_args()
    try:
        test_output = args.test_output.resolve() if args.test_output is not None else None
        build(args.sdk.resolve(), args.output.resolve(), test_output)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")
    print(f"Wrote {args.output}")
    if args.test_output:
        print(f"Wrote {args.test_output}")


if __name__ == "__main__":
    main()
