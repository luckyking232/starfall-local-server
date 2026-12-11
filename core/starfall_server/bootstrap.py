"""Serve a validated local update snapshot over loopback HTTP."""
import hashlib
import ipaddress
import json
import re
import stat
import tempfile
import threading
from dataclasses import dataclass
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from socket import SHUT_RDWR
from socketserver import TCPServer
from types import MappingProxyType
from urllib.parse import urlsplit


HOST = "127.0.0.1"
UPDATE_HOST = "elpis.17995cdn.com"
UPDATE_PATH = "/Android/UpdateInfo/updateinfo.json"
BUNDLES_PATH = "/Android/Bundles"
CATEGORIES = ("Arts", "Data", "Other", "Video")
MAX_MANIFEST_BYTES = 64 * 1024
MAX_CATALOG_BYTES = 16 * 1024 * 1024
MAX_INT64 = (1 << 63) - 1
MAX_CONNECT_TARGETS = 16
MAX_DNS_HOST_LENGTH = 253
REQUEST_TIMEOUT = 2
JSON_TYPE = "application/json"
CATALOG_TYPE = "application/octet-stream"


def _md5(content):
    return hashlib.md5(content, usedforsecurity=False).hexdigest()


def _read_bounded(path, limit):
    if not stat.S_ISREG(path.lstat().st_mode):
        raise ValueError("snapshot file must be a regular file")
    with path.open("rb") as stream:
        content = stream.read(limit + 1)
    if len(content) > limit:
        raise ValueError("snapshot file exceeds its byte limit")
    return content


def _unique_members(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate manifest key")
        result[key] = value
    return result


def _integer(value, minimum, maximum):
    return type(value) is int and minimum <= value <= maximum


@dataclass(frozen=True)
class _Catalog:
    name: str
    digest: str
    size: int
    version: int

    @property
    def filename(self):
        return f"{self.name.lower()}_{self.digest}.json"


@dataclass(frozen=True)
class _Manifest:
    content: bytes
    timestamp: int
    version: str
    catalogs: tuple[_Catalog, ...]

    @property
    def filename(self):
        return f"versions_v{self.version}_{self.timestamp}.json"

    def info(self, port):
        return {
            "timestamp": self.timestamp,
            "file": self.filename,
            "size": len(self.content),
            "hash": _md5(self.content),
            "downloadURL": f"http://{HOST}:{port}{BUNDLES_PATH}",
            "playerURL": "",
            "latestVersion": "2.0.0", "latestVersion_HP": "2.0.0", "latestVersion_BL": "2.0.0",
            "minVersion": "2.0.0", "minVersion_HP": "2.0.0", "minVersion_BL": "2.0.0",
            "iosReviewFile": "", "iosReviewFileHash": "", "iosReviewVersion": "",
        }


def _read_manifest(resources):
    if resources.is_symlink():
        raise ValueError("snapshot directory must not be a symlink")
    if not any(entry.name == "versions.json" for entry in resources.iterdir()):
        raise FileNotFoundError("versions.json")
    content = _read_bounded(resources / "versions.json", MAX_MANIFEST_BYTES)
    document = json.loads(content.decode("utf-8"), object_pairs_hook=_unique_members)
    if not isinstance(document, dict) or document.keys() != {"timestamp", "data"}:
        raise ValueError("invalid version manifest")
    timestamp, entries = document["timestamp"], document["data"]
    if not _integer(timestamp, 1, MAX_INT64) or not isinstance(entries, list) or len(entries) != 4:
        raise ValueError("invalid version timestamp or catalog list")

    catalogs = {}
    for entry in entries:
        if not isinstance(entry, dict) or entry.keys() != {"name", "hash", "size", "ver"}:
            raise ValueError("invalid catalog metadata")
        name, digest, size, version = entry["name"], entry["hash"], entry["size"], entry["ver"]
        if (name not in CATEGORIES or name in catalogs or not isinstance(digest, str)
                or not re.fullmatch(r"[0-9a-f]{32}", digest)
                or not _integer(size, 1, MAX_CATALOG_BYTES)
                or not _integer(version, 0, MAX_INT64)):
            raise ValueError("invalid or duplicate catalog metadata")
        catalogs[name] = _Catalog(name, digest, size, version)
    ordered = tuple(catalogs[category] for category in CATEGORIES)
    version = ".".join(f"{catalog.name[0]}{catalog.version}" for catalog in ordered)
    return _Manifest(content, timestamp, version, ordered)


def _read_catalogs(resources, manifest):
    names = {catalog.filename for catalog in manifest.catalogs}
    if names.difference(entry.name for entry in resources.iterdir()):
        raise FileNotFoundError("snapshot catalog")
    payloads = {}
    for catalog in manifest.catalogs:
        content = _read_bounded(resources / catalog.filename, catalog.size)
        if len(content) != catalog.size or _md5(content) != catalog.digest:
            raise ValueError("catalog size or digest mismatch")
        payloads[f"{BUNDLES_PATH}/{catalog.filename}"] = ("catalog", CATALOG_TYPE, content)
    return payloads


def _connect_authority(target):
    # A fully qualified DNS name can include a trailing dot and a five-digit port.
    if len(target) > MAX_DNS_HOST_LENGTH + 7:
        return None
    match = re.fullmatch(r"(\[[0-9A-Fa-f:.]+\]|[A-Za-z0-9.-]+):([0-9]{1,5})", target)
    if match is None:
        return None
    host, port_text = match.groups()
    port = int(port_text)
    if not 1 <= port <= 65535:
        return None
    if host.startswith("["):
        try:
            return f"[{ipaddress.IPv6Address(host[1:-1])}]:{port}"
        except ValueError:
            return None

    name = host.lower().removesuffix(".")
    if name.replace(".", "").isdigit():
        # Reject malformed numeric hosts rather than treating them as DNS names.
        try:
            return f"{ipaddress.IPv4Address(host)}:{port}"
        except ValueError:
            return None
    if len(name) > MAX_DNS_HOST_LENGTH or any(
        not re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", label)
        for label in name.split(".")
    ):
        return None
    return f"{name}:{port}"


def _update_status(*, port=0, manifest=None, problem="not_started", counts=None, last_event=None,
                   connect_targets=None):
    return {
        "running": port != 0,
        "host": HOST,
        "port": port,
        "ready": port != 0 and problem is None,
        "version": manifest.version if manifest else None,
        "timestamp": manifest.timestamp if manifest else None,
        "problem": problem,
        "counts": dict(counts) if counts is not None else dict.fromkeys(
            ("connections", "requests", "update_info", "manifest", "catalog",
             "rejected", "tls_required"), 0),
        "connect_targets": dict(connect_targets) if connect_targets is not None else {},
        "last_event": dict(last_event) if last_event is not None else None,
    }


def idle_update_status():
    return _update_status()


def _write_status(path, status):
    if path is None:
        return
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent,
                                         prefix=f".{path.name}.", delete=False) as stream:
            temporary = Path(stream.name)
            json.dump(status, stream)
        temporary.replace(path)
    except OSError:
        # The listener still reports live status through the bridge if diagnostics cannot be saved.
        if temporary is not None:
            try:
                temporary.unlink(missing_ok=True)
            except OSError:
                pass


def _close_request(request):
    try:
        request.shutdown(SHUT_RDWR)
    except OSError:
        pass


class _UpdateHTTP(HTTPServer):
    timeout = 0.05

    def __init__(self, resources, status_path, manifest, problem):
        self.manifest = manifest
        self.problem = problem
        self.paths = {UPDATE_PATH}
        self.status_path = status_path
        self.counts = idle_update_status()["counts"]
        self.connect_targets = {}
        self.last_event = None
        self.status_lock = threading.Lock()
        self.stopping = threading.Event()
        super().__init__((HOST, 0), _UpdateHandler)
        try:
            self.payloads = MappingProxyType(self._load_payloads(resources))
        except BaseException:
            self.server_close()
            raise

    def server_bind(self):
        # HTTPServer.server_bind performs a reverse lookup by default.
        TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address

    def _load_payloads(self, resources):
        if self.manifest is None:
            return {}
        manifest_path = f"{BUNDLES_PATH}/{self.manifest.filename}"
        self.paths.add(manifest_path)
        self.paths.update(f"{BUNDLES_PATH}/{catalog.filename}" for catalog in self.manifest.catalogs)
        try:
            catalogs = _read_catalogs(resources, self.manifest)
        except FileNotFoundError:
            self.problem = "missing_catalog"
            return {}
        except (OSError, ValueError):
            self.problem = "invalid_catalog"
            return {}
        return {
            UPDATE_PATH: ("update_info", JSON_TYPE, json.dumps(self.manifest.info(self.server_port)).encode()),
            manifest_path: ("manifest", JSON_TYPE, self.manifest.content),
            **catalogs,
        }

    def process_request(self, request, address):
        # A total deadline also covers peers that trickle one byte at a time.
        timer = threading.Timer(REQUEST_TIMEOUT, _close_request, (request,))
        timer.daemon = True
        timer.start()
        try:
            with self.status_lock:
                self.counts["connections"] += 1
                self._save_status()
            super().process_request(request, address)
        finally:
            timer.cancel()
            timer.join()

    def handle_error(self, request, address):
        # The HTTP parser and peer failures must not put request details on stderr.
        pass

    def status(self):
        with self.status_lock:
            return self._status()

    def start_worker(self):
        thread = None
        try:
            thread = threading.Thread(target=self._serve, daemon=True, name="starfall-update")
            # Publish the start before the worker can publish its exit.
            with self.status_lock:
                thread.start()
                self._save_status()
        except BaseException:
            self.stopping.set()
            if thread is not None and thread.is_alive():
                thread.join()
            self._close("listener_failed")
            raise
        return thread

    def _serve(self):
        problem = "listener_failed"
        try:
            while not self.stopping.is_set():
                self.handle_request()
            problem = None
        except Exception:
            # Persist a sanitized failure without emitting parser or request details.
            pass
        finally:
            self._close(problem)

    def _close(self, problem):
        with self.status_lock:
            if problem is not None:
                self.problem = problem
            self.server_close()
            self._save_status()

    def _status(self):
        return _update_status(port=self.server_port if self.fileno() >= 0 else 0,
                              manifest=self.manifest,
                              problem=self.problem, counts=self.counts, last_event=self.last_event,
                              connect_targets=self.connect_targets)

    def _save_status(self):
        _write_status(self.status_path, self._status())

    def record(self, kind, code, connect_target, *, response_complete, body_sent):
        with self.status_lock:
            self.counts["requests"] += 1
            if code >= 400:
                self.counts["rejected"] += 1
            # CONNECT counts the local decision. Resources count complete GET bodies.
            if kind == "tls_required" or (code == 200 and body_sent):
                self.counts[kind] += 1
            self.last_event = {"kind": kind, "status": code, "response_complete": response_complete,
                               "body_sent": body_sent}
            if kind == "tls_required":
                self.last_event["target"] = (
                    "update_host" if connect_target == f"{UPDATE_HOST}:443" else "other"
                )
                key = connect_target
                if key is None:
                    key = "redacted"
                elif (key not in self.connect_targets and
                      len(self.connect_targets.keys() - {"redacted", "overflow"}) >= MAX_CONNECT_TARGETS):
                    key = "overflow"
                self.connect_targets[key] = self.connect_targets.get(key, 0) + 1
            self._save_status()


class _UpdateHandler(BaseHTTPRequestHandler):
    timeout = REQUEST_TIMEOUT
    server_version = "StarfallLocal"
    sys_version = ""

    def log_message(self, format, *args):
        pass

    def send_error(self, code, message=None, explain=None):
        if code == 501:
            self._respond(405, "method_rejected")
        else:
            self._respond(code, "malformed_request")

    def _respond(self, code, kind, *, body=None, content_type=JSON_TYPE, connect_target=None):
        if body is None:
            body = json.dumps({"error": kind}).encode()
        self.close_connection = True
        response_complete = body_sent = False
        try:
            self.send_response(code)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Connection", "close")
            if code == 405:
                self.send_header("Allow", "GET, HEAD")
            self.end_headers()
            if self.command == "HEAD":
                response_complete = self.request_version != "HTTP/0.9"
            else:
                body_sent = self.wfile.write(body) == len(body)
                response_complete = body_sent
        finally:
            self.server.record(kind, code, connect_target, response_complete=response_complete,
                               body_sent=body_sent)

    def do_CONNECT(self):
        self._respond(403, "tls_required", connect_target=_connect_authority(self.path))

    def _route(self):
        # BaseHTTPRequestHandler normalizes multiple leading slashes in self.path.
        target = self.requestline.split()[1]
        if any(not 0x21 <= ord(character) <= 0x7e for character in target) or "?" in target or "#" in target:
            return None
        hosts = self.headers.get_all("Host", [])
        if len(hosts) > 1:
            return None
        host = hosts[0].lower() if hosts else ""
        update_hosts = (UPDATE_HOST, f"{UPDATE_HOST}:80")
        if target.startswith("/") and not target.startswith("//"):
            if host in (HOST, f"{HOST}:{self.server.server_port}", *update_hosts):
                return target
            return None
        try:
            url = urlsplit(target)
        except ValueError:
            return None
        if (url.scheme == "http" and url.netloc.lower() in update_hosts
                and (not hosts or host in update_hosts)):
            return url.path
        return None

    def do_GET(self):
        route = self._route()
        if route is None:
            self._respond(403, "target_rejected")
        elif route not in self.server.paths:
            self._respond(404, "route_unknown")
        elif self.server.problem is not None:
            self._respond(503, "snapshot_unavailable")
        else:
            kind, content_type, body = self.server.payloads[route]
            self._respond(200, kind, body=body, content_type=content_type)

    do_HEAD = do_GET


class UpdateServer:
    """An independently restartable listener for the App's private resource directory."""

    def __init__(self, resources: Path, *, status_path: Path | None = None):
        self._resources = Path(resources)
        self._status_path = Path(status_path) if status_path is not None else None
        self._lifecycle = threading.Lock()
        self._http = None
        self._thread = None
        self._stopped = idle_update_status()

    @property
    def running(self):
        with self._lifecycle:
            return self._running()

    @property
    def port(self):
        with self._lifecycle:
            return self._http.server_port if self._running() else 0

    def _running(self):
        return self._http is not None and self._http.fileno() >= 0

    def status(self):
        with self._lifecycle:
            if self._http is not None:
                return self._http.status()
            return {**self._stopped, "counts": dict(self._stopped["counts"]),
                    "connect_targets": dict(self._stopped["connect_targets"]),
                    "last_event": (dict(self._stopped["last_event"])
                                   if self._stopped["last_event"] is not None else None)}

    def start(self):
        with self._lifecycle:
            if self._running():
                return
            self._stop()
            manifest = None
            problem = None
            try:
                manifest = _read_manifest(self._resources)
            except FileNotFoundError:
                problem = "missing_manifest"
            except (OSError, RecursionError, ValueError):
                problem = "invalid_manifest"
            listener = _UpdateHTTP(self._resources, self._status_path, manifest, problem)
            thread = listener.start_worker()
            self._http, self._thread = listener, thread

    def stop(self):
        with self._lifecycle:
            self._stop()

    def _stop(self):
        if self._http is None:
            return
        self._http.stopping.set()
        self._thread.join()
        self._stopped = self._http.status()
        self._http, self._thread = None, None
