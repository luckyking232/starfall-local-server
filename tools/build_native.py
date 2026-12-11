"""Build the Android NativeActivity library with Clang and the JDK JNI header."""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "native"
FILENAME = "libstarfall_bootstrap.so"
TARGETS = {
    "arm64-v8a": "aarch64-linux-android22",
    "armeabi-v7a": "armv7a-linux-androideabi22",
}


def jdk_include() -> Path:
    java_home = os.environ.get("JAVA_HOME")
    javac = shutil.which("javac")
    candidates = []
    if java_home:
        candidates.append(Path(java_home))
    if javac:
        candidates.append(Path(javac).resolve().parents[1])
    for candidate in candidates:
        jni = candidate / "include"
        if (jni / "jni.h").is_file():
            return jni
    raise ValueError("JDK JNI header missing. Set JAVA_HOME or put the JDK javac on PATH.")


def build(output: Path, abi: str = "arm64-v8a") -> None:
    if output.suffix != ".so":
        raise ValueError("native library output must have a .so suffix")
    clang = shutil.which("clang")
    if not clang or not shutil.which("ld.lld"):
        raise ValueError("Clang and ld.lld must be on PATH")
    jni = jdk_include()
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent, prefix=".native-bootstrap-") as staging:
        library = Path(staging) / FILENAME
        command = [
            clang, f"--target={TARGETS[abi]}", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
            "-fPIC", "-fvisibility=hidden", "-ffreestanding", "-fno-stack-protector", "-nostdlib",
            "-shared", "-fuse-ld=lld", f"-Wl,-z,defs,-z,nodelete,-z,max-page-size=16384,-soname,{FILENAME}",
            "-I", str(SOURCE / "include"), "-I", str(jni), "-o", str(library), str(SOURCE / "bootstrap.c"),
        ]
        subprocess.run(command, cwd=ROOT, check=True)
        os.replace(library, output)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--abi", choices=TARGETS, default="arm64-v8a")
    parser.add_argument("--output", type=Path, required=True)
    arguments = parser.parse_args()
    try:
        output = arguments.output.resolve()
        build(output, arguments.abi)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")
    print(f"Wrote {output}")


if __name__ == "__main__":
    main()
