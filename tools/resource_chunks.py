"""Split a base APK into Git-sized binary parts and verify its exact restoration."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import tempfile


MAX_CHUNK_SIZE = 50 * 1024 * 1024
MAX_MANIFEST_SIZE = 16 * 1024 * 1024
# An indented part entry uses at least 145 bytes including its separator.
MIN_PART_MANIFEST_BYTES = 145
BUFFER_SIZE = 1024 * 1024
INVALID_FILENAME_CHARACTERS = re.compile(r'[<>:"/\\|?*\x00-\x1f]')
WINDOWS_DEVICE_NAME = re.compile(r"CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|(?:COM|LPT)[1-9¹²³]", re.I)


def _check_chunk_size(value: int) -> None:
    if type(value) is not int or not 1 <= value <= MAX_CHUNK_SIZE:
        raise ValueError(f"chunkSize must be an integer between 1 and {MAX_CHUNK_SIZE}")


def split_file(source: Path, output_dir: Path, chunk_size: int = MAX_CHUNK_SIZE) -> dict:
    """Write the manifest and binary parts without overwriting files in output_dir."""
    _check_chunk_size(chunk_size)
    if not stat.S_ISREG(source.stat().st_mode):
        raise ValueError(f"source must be a regular file: {source}")

    manifest_path = output_dir / "manifest.json"
    full_digest = hashlib.sha256()
    parts = []
    manifest = {
        "schema": 1,
        "name": source.name,
        "size": 0,
        "sha256": "0" * 64,
        "chunkSize": chunk_size,
        "parts": parts,
    }
    # The empty manifest with size zero gives a lower bound on header length.
    header_bytes = len(json.dumps(manifest, indent=2)) + 1
    part_limit = (MAX_MANIFEST_SIZE - header_bytes) // MIN_PART_MANIFEST_BYTES
    created = []
    total_size = 0
    with source.open("rb") as original:
        source_size = os.fstat(original.fileno()).st_size
        expected_parts = (source_size + chunk_size - 1) // chunk_size
        if expected_parts > part_limit:
            raise ValueError("manifest exceeds the size limit")
        output_dir.mkdir(parents=True, exist_ok=True)
        try:
            # Reserve the manifest name before writing any parts so parallel splits cannot mix files.
            with manifest_path.open("xb") as manifest_file:
                created.append(manifest_path)
                read_size = min(BUFFER_SIZE, chunk_size)
                while block := original.read(read_size):
                    if len(parts) >= part_limit:
                        raise ValueError("manifest exceeds the size limit")
                    part_path = output_dir / f"part-{len(parts):05d}.bin"
                    part_digest = hashlib.sha256()
                    part_size = 0
                    with part_path.open("xb") as part_file:
                        created.append(part_path)
                        while block:
                            part_file.write(block)
                            part_size += len(block)
                            part_digest.update(block)
                            full_digest.update(block)
                            remaining = chunk_size - part_size
                            if remaining == 0:
                                break
                            block = original.read(min(BUFFER_SIZE, remaining))
                    total_size += part_size
                    parts.append({"path": part_path.name, "size": part_size, "sha256": part_digest.hexdigest()})
                manifest["size"] = total_size
                manifest["sha256"] = full_digest.hexdigest()
                contents = (json.dumps(manifest, indent=2) + "\n").encode("utf-8")
                if len(contents) > MAX_MANIFEST_SIZE:
                    raise ValueError("manifest exceeds the size limit")
                manifest_file.write(contents)
        except BaseException:
            for path in reversed(created):
                path.unlink(missing_ok=True)
            raise
    return manifest


def _check_digest(value: object, field: str) -> None:
    if not isinstance(value, str) or not re.fullmatch("[0-9a-f]{64}", value):
        raise ValueError(f"{field} must be a lowercase SHA-256 hex digest")


def _check_filename(value: object) -> None:
    if (
        not isinstance(value, str)
        or not value
        or value.endswith((" ", "."))
        or INVALID_FILENAME_CHARACTERS.search(value)
        or WINDOWS_DEVICE_NAME.fullmatch(value.partition(".")[0].rstrip(" "))
    ):
        raise ValueError(f"part path must be a simple relative filename: {value!r}")


def _read_manifest(path: Path) -> dict:
    with path.open("rb") as manifest_file:
        contents = manifest_file.read(MAX_MANIFEST_SIZE + 1)
    if len(contents) > MAX_MANIFEST_SIZE:
        raise ValueError("manifest exceeds the size limit")
    manifest = json.loads(contents.decode("utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("manifest must be an object")
    schema = manifest.get("schema")
    if type(schema) is not int or schema != 1:
        raise ValueError("schema must be the integer 1")
    name = manifest.get("name")
    if not isinstance(name, str) or not name:
        raise ValueError("name must be a nonempty string")
    size = manifest.get("size")
    if type(size) is not int or size < 0:
        raise ValueError("size must be a nonnegative integer")
    _check_digest(manifest.get("sha256"), "sha256")
    chunk_size = manifest.get("chunkSize")
    _check_chunk_size(chunk_size)
    parts = manifest.get("parts")
    if not isinstance(parts, list) or len(parts) != (size + chunk_size - 1) // chunk_size:
        raise ValueError("parts must contain the number of chunks implied by size and chunkSize")

    seen = set()
    for index, part in enumerate(parts):
        if not isinstance(part, dict):
            raise ValueError(f"part {index} must be an object")
        filename = part.get("path")
        _check_filename(filename)
        normalized = filename.casefold()
        if normalized in seen:
            raise ValueError(f"duplicate part path: {filename}")
        seen.add(normalized)
        part_size = part.get("size")
        expected_size = min(chunk_size, size - index * chunk_size)
        if type(part_size) is not int or part_size != expected_size:
            raise ValueError(f"{filename}: part size must be the integer {expected_size}")
        _check_digest(part.get("sha256"), f"{filename} sha256")
    return manifest


def _reject_output_alias(output: Path, input_file: Path) -> None:
    if (
        output.resolve() == input_file.resolve()
        or (output.exists() and input_file.exists() and output.samefile(input_file))
    ):
        raise ValueError(f"output aliases an input file: {input_file}")


def _copy_part(path, target, part, full_digest):
    part_digest = hashlib.sha256()
    remaining = part["size"]
    with path.open("rb") as piece:
        while remaining:
            block = piece.read(min(BUFFER_SIZE, remaining))
            if not block:
                break
            target.write(block)
            part_digest.update(block)
            full_digest.update(block)
            remaining -= len(block)
        if remaining or piece.read(1):
            raise ValueError(f"{path}: size does not match the manifest")
    if part_digest.hexdigest() != part["sha256"]:
        raise ValueError(f"{path}: SHA-256 does not match the manifest")


def restore_file(manifest_path: Path, output: Path) -> Path:
    """Validate all parts and atomically replace output with the unchanged APK bytes."""
    _reject_output_alias(output, manifest_path)
    manifest = _read_manifest(manifest_path)
    output.parent.mkdir(parents=True, exist_ok=True)
    parts_dir = manifest_path.parent.resolve()
    full_digest = hashlib.sha256()
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="wb", dir=output.parent, prefix=".resource-chunks-", suffix=".tmp", delete=False
        ) as target:
            temporary = Path(target.name)
            for part in manifest["parts"]:
                path = parts_dir / part["path"]
                if path.is_symlink() or path.resolve().parent != parts_dir:
                    raise ValueError(f"symbolic link or redirected part path: {path}")
                if not stat.S_ISREG(path.stat().st_mode):
                    raise ValueError(f"part must be a regular file: {path}")
                _reject_output_alias(output, path)
                _copy_part(path, target, part, full_digest)
            if target.tell() != manifest["size"]:
                raise ValueError("restored size does not match the manifest")
            if full_digest.hexdigest() != manifest["sha256"]:
                raise ValueError("restored full SHA-256 does not match the manifest")
        os.replace(temporary, output)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    split = commands.add_parser("split", help="write the binary parts and their manifest")
    split.add_argument("--source", type=Path, required=True)
    split.add_argument("--output-dir", type=Path, required=True)
    split.add_argument("--chunk-size", type=int, default=MAX_CHUNK_SIZE)
    restore = commands.add_parser("restore", help="verify and reassemble the binary parts")
    restore.add_argument("--manifest", type=Path, required=True)
    restore.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.command == "split":
            split_file(args.source, args.output_dir, args.chunk_size)
        else:
            restore_file(args.manifest, args.output)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
