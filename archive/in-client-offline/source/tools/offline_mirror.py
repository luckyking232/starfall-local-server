from __future__ import annotations

import argparse
import copy
import hashlib
import json
import re
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path, PurePosixPath
from urllib.parse import urlsplit

from tools.lua_bundle import load_environment, save_environment, split_prefix


DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18080
TARGET_BUNDLE = "assets_lualogic.bundle"
CATEGORIES = {"Arts", "Data", "Other", "Video"}
BUNDLE_PATH = re.compile(r"/Android/Bundles/([0-9a-f]{32})\.bundle\Z")
RANGE = re.compile(r"bytes=(\d*)-(\d*)\Z")


def _json_bytes(value: object) -> bytes:
    return json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def _md5(payload: bytes) -> str:
    return hashlib.md5(payload).hexdigest()


def _catalog(environment):
    for asset_object in environment.objects:
        if getattr(getattr(asset_object, "type", None), "name", "") != "MonoBehaviour":
            continue
        candidate = asset_object.read()
        if hasattr(candidate, "bundles") and hasattr(candidate, "assets"):
            return candidate
    raise ValueError("Data 清单中未找到包含 bundles/assets 的 MonoBehaviour")


def _catalog_bundle(catalog, name: str):
    matches = [item for item in catalog.bundles if str(getattr(item, "name", "")) == name]
    if len(matches) != 1:
        raise ValueError(f"Data 清单中 {name} 的数量应为 1，实际 {len(matches)}")
    return matches[0]


def patch_data_catalog(original: bytes, *, patched_bundle: bytes, work_dir: Path) -> bytes:
    prefix, _unity = split_prefix(original)
    bundle_hash = _md5(patched_bundle)
    bundle_size = len(patched_bundle)
    environment = load_environment(original)
    catalog = _catalog(environment)
    target = _catalog_bundle(catalog, TARGET_BUNDLE)
    target.hash = bundle_hash
    target.size = bundle_size
    catalog.save()
    patched = save_environment(environment, prefix, work_dir)

    check = _catalog_bundle(_catalog(load_environment(patched)), TARGET_BUNDLE)
    if str(check.hash).lower() != bundle_hash or int(check.size) != bundle_size:
        raise ValueError(
            f"Data 清单回读校验失败：hash={check.hash}, size={check.size}, "
            f"expected_hash={bundle_hash}, expected_size={bundle_size}"
        )
    return patched


def _safe_output(root: Path, output: Path) -> None:
    resolved_root = root.resolve()
    resolved_output = output.resolve()
    if resolved_output == resolved_root or resolved_root in resolved_output.parents:
        raise ValueError("覆盖输出目录必须位于原始镜像之外")


def _snapshot_bundle(snapshot: dict, name: str) -> dict:
    matches = [item for item in snapshot.get("bundles", ()) if item.get("name") == name]
    if len(matches) != 1:
        raise ValueError(f"snapshot.json 中 {name} 的数量应为 1，实际 {len(matches)}")
    return matches[0]


def build_offline_overlay(root: Path, patched_bundle: Path, output: Path) -> dict:
    root = Path(root)
    patched_bundle = Path(patched_bundle)
    output = Path(output)
    _safe_output(root, output)
    snapshot = json.loads((root / "snapshot.json").read_text(encoding="utf-8"))
    bundle_payload = patched_bundle.read_bytes()
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".data-patch-", dir=output) as work_dir:
        data_payload = patch_data_catalog(
            (root / "catalogs" / "Data.json").read_bytes(),
            patched_bundle=bundle_payload,
            work_dir=Path(work_dir),
        )

    bundle_hash = _md5(bundle_payload)
    data_hash = _md5(data_payload)
    data_name = f"data_{data_hash}.json"
    bundle_target = output / "bundles" / f"{bundle_hash}.bundle"
    data_target = output / "catalogs" / data_name
    bundle_target.parent.mkdir(parents=True, exist_ok=True)
    data_target.parent.mkdir(parents=True, exist_ok=True)
    bundle_target.write_bytes(bundle_payload)
    data_target.write_bytes(data_payload)

    version_data = copy.deepcopy(snapshot["version_data"])
    data_categories = [item for item in version_data.get("data", ()) if item.get("name") == "Data"]
    if len(data_categories) != 1:
        raise ValueError(f"versions 中 Data 类别的数量应为 1，实际 {len(data_categories)}")
    original_data = data_categories[0]
    original_data_hash = str(original_data["hash"])
    original_data_size = int(original_data["size"])
    data_categories[0]["hash"] = data_hash
    data_categories[0]["size"] = len(data_payload)
    versions_raw = _json_bytes(version_data)
    (output / "versions.json").write_bytes(versions_raw)

    update_info = copy.deepcopy(snapshot["update_info"])
    update_info["hash"] = _md5(versions_raw)
    update_info["size"] = len(versions_raw)
    (output / "updateinfo.json").write_bytes(_json_bytes(update_info))

    mirror_catalogs = {}
    remote_names = snapshot.get("catalog_remote_names", {})
    for item in snapshot["version_data"].get("data", ()):
        category = item.get("name")
        if category not in CATEGORIES:
            continue
        remote_name = str(remote_names.get(category) or f"{category.lower()}_{item['hash']}.json")
        mirror_catalogs[f"/Android/Bundles/{remote_name}"] = f"catalogs/{category}.json"
    original_bundle = _snapshot_bundle(snapshot, TARGET_BUNDLE)
    version_file = str(snapshot["version_file"])
    manifest = {
        "timestamp": int(snapshot["timestamp"]),
        "version_file": version_file,
        "routes": {
            "/Android/UpdateInfo/updateinfo.json": "updateinfo.json",
            f"/Android/Bundles/{version_file}": "versions.json",
            f"/Android/Bundles/{data_name}": f"catalogs/{data_name}",
            f"/Android/Bundles/{bundle_hash}.bundle": f"bundles/{bundle_hash}.bundle",
        },
        "mirror": {
            "catalogs": mirror_catalogs,
            "bundle_directory": "bundles",
        },
        "original": {
            "data_hash": original_data_hash,
            "data_size": original_data_size,
            "bundle_hash": str(original_bundle["hash"]),
            "bundle_size": int(original_bundle["size"]),
        },
        "patched": {
            "data_name": data_name,
            "data_hash": data_hash,
            "data_size": len(data_payload),
            "bundle_name": TARGET_BUNDLE,
            "bundle_hash": bundle_hash,
            "bundle_size": len(bundle_payload),
        },
    }
    (output / "offline-manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return manifest


def _safe_file(root: Path, relative: str) -> Path:
    path = PurePosixPath(relative)
    if path.is_absolute() or not path.parts or ".." in path.parts or "\\" in relative:
        raise ValueError(f"不安全的覆盖路径：{relative}")
    resolved_root = root.resolve()
    candidate = root.joinpath(*path.parts).resolve()
    if candidate != resolved_root and resolved_root not in candidate.parents:
        raise ValueError(f"覆盖路径越界：{relative}")
    return candidate


def _parse_range(value: str, size: int) -> tuple[int, int]:
    match = RANGE.fullmatch(value)
    if match is None:
        raise ValueError("Range 格式无效")
    first, last = match.groups()
    if not first and not last:
        raise ValueError("Range 缺少边界")
    if first:
        start = int(first)
        if start >= size:
            raise ValueError("Range 起点越界")
        end = int(last) if last else size - 1
        if end < start:
            raise ValueError("Range 边界倒置")
        return start, min(end, size - 1)
    suffix = int(last)
    if suffix <= 0 or size == 0:
        raise ValueError("Range 后缀无效")
    return max(0, size - suffix), size - 1


class _OfflineRequestHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        self._serve(send_body=True)

    def do_HEAD(self):
        self._serve(send_body=False)

    def _serve(self, *, send_body: bool) -> None:
        path = urlsplit(self.path).path
        resource = self.server.routes.get(path)
        if resource is None:
            match = BUNDLE_PATH.fullmatch(path)
            if match is not None and match.group(1) in self.server.bundle_hashes:
                resource = (
                    self.server.root / "bundles" / f"{match.group(1)}.bundle",
                    "application/octet-stream",
                )
        if resource is None:
            self._empty_response(404)
            return
        file_path, content_type = resource
        try:
            with file_path.open("rb") as source:
                size = file_path.stat().st_size
                range_value = self.headers.get("Range")
                try:
                    byte_range = _parse_range(range_value, size) if range_value is not None else None
                except ValueError:
                    self.send_response(416)
                    self.send_header("Content-Range", f"bytes */{size}")
                    self.send_header("Accept-Ranges", "bytes")
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                if byte_range is None:
                    status = 200
                    start = 0
                    length = size
                else:
                    status = 206
                    start, end = byte_range
                    length = end - start + 1
                self.send_response(status)
                self.send_header("Content-Type", content_type)
                self.send_header("Content-Length", str(length))
                self.send_header("Accept-Ranges", "bytes")
                if byte_range is not None:
                    self.send_header("Content-Range", f"bytes {start}-{start + length - 1}/{size}")
                self.end_headers()
                if not send_body:
                    return
                source.seek(start)
                remaining = length
                while remaining:
                    chunk = source.read(min(1024 * 1024, remaining))
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    remaining -= len(chunk)
        except (BrokenPipeError, ConnectionResetError):
            return
        except OSError:
            self._empty_response(404)

    def _empty_response(self, status: int) -> None:
        self.send_response(status)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def log_request(self, code="-", _size="-"):
        path = self.server.request_log
        if path is None:
            return
        entry = {
            "timestamp": time.time(),
            "method": self.command,
            "path": urlsplit(self.path).path,
            "status": int(code),
            "range": self.headers.get("Range"),
        }
        with self.server.log_lock, path.open("a", encoding="utf-8") as log:
            log.write(json.dumps(entry, ensure_ascii=False, separators=(",", ":")) + "\n")

    def log_message(self, _format, *_args):
        return


def make_server(
    root: Path,
    overlay: Path,
    host: str = DEFAULT_HOST,
    port: int = DEFAULT_PORT,
    request_log: Path | None = None,
) -> ThreadingHTTPServer:
    root = Path(root)
    overlay = Path(overlay)
    snapshot = json.loads((root / "snapshot.json").read_text(encoding="utf-8"))
    manifest = json.loads((overlay / "offline-manifest.json").read_text(encoding="utf-8"))
    routes = {}
    for route, relative in manifest["routes"].items():
        content_type = "application/octet-stream" if route.endswith(".bundle") else "application/json"
        routes[route] = (_safe_file(overlay, relative), content_type)
    for route, relative in manifest["mirror"]["catalogs"].items():
        routes.setdefault(route, (_safe_file(root, relative), "application/json"))
    server = ThreadingHTTPServer((host, port), _OfflineRequestHandler)
    server.daemon_threads = True
    server.root = root
    server.routes = routes
    server.bundle_hashes = {
        str(item["hash"]).lower() for item in snapshot.get("bundles", ()) if "hash" in item
    }
    server.request_log = Path(request_log) if request_log is not None else None
    server.log_lock = threading.Lock()
    if server.request_log is not None:
        _safe_output(root, server.request_log)
        server.request_log.parent.mkdir(parents=True, exist_ok=True)
    return server


def main() -> int:
    parser = argparse.ArgumentParser(description="开发期本机离线资源覆盖服务")
    subparsers = parser.add_subparsers(dest="command", required=True)
    patch_parser = subparsers.add_parser("patch")
    patch_parser.add_argument("root", type=Path)
    patch_parser.add_argument("patched_bundle", type=Path)
    patch_parser.add_argument("output", type=Path)
    serve_parser = subparsers.add_parser("serve")
    serve_parser.add_argument("root", type=Path)
    serve_parser.add_argument("overlay", type=Path)
    serve_parser.add_argument("--host", default=DEFAULT_HOST)
    serve_parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    if args.command == "patch":
        manifest = build_offline_overlay(args.root, args.patched_bundle, args.output)
        print(json.dumps(manifest, ensure_ascii=False, indent=2))
        return 0
    with make_server(args.root, args.overlay, host=args.host, port=args.port) as server:
        host, port = server.server_address[:2]
        print(f"离线资源服务：http://{host}:{port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
