"""JSON-only platform seam for the shared TCP and update listeners."""
import json
import threading
from contextlib import suppress
from pathlib import Path

from .bootstrap import UpdateServer, idle_update_status
from .client import exercise
from .gateway import LocalServer

_lock = threading.RLock()
_server = None
_update = None
_data_dir = None


def _status():
    return {"running": bool(_server and _server.running), "host": "127.0.0.1",
            "port": _server.port if _server and _server.running else 0,
            "slot_id": "demo", "client_access": "not_verified",
            "update": _update.status() if _update is not None else idle_update_status()}


def start(data_dir):
    global _server, _update, _data_dir
    with _lock:
        server, update = None, None
        try:
            if not isinstance(data_dir, str) or not data_dir.strip():
                raise ValueError("a private data directory is required")
            requested = Path(data_dir).resolve()
            if _server and _server.running:
                if requested != _data_dir:
                    raise ValueError("stop the current server before changing the data directory")
                if _update and _update.running:
                    return json.dumps(_status())
            if _server:
                stop()
            server = LocalServer(requested)
            server.start()
            update = UpdateServer(requested / "resources", status_path=requested / "bootstrap-status.json")
            update.start()
            _server, _update = server, update
            _data_dir = requested
            return json.dumps(_status())
        except Exception as error:
            for listener in (update, server):
                if listener is not None:
                    with suppress(Exception):
                        listener.stop()
            result = _status()
            result["error"] = str(error)
            return json.dumps(result, ensure_ascii=False)


def status():
    with _lock:
        return json.dumps(_status())


def stop():
    global _server, _data_dir
    with _lock:
        try:
            if _update is not None:
                _update.stop()
        finally:
            if _server:
                _server.stop()
        _server, _data_dir = None, None
        return json.dumps(_status())


def run_demo():
    with _lock:
        if not _server or not _server.running:
            return json.dumps({"ok": False, "error": "请先启动本地服务。"}, ensure_ascii=False)
        try:
            return json.dumps(exercise(_server.port), ensure_ascii=False)
        except Exception as error:
            return json.dumps({"ok": False, "error": str(error)}, ensure_ascii=False)
