"""PC host for the exact core source embedded by the Android App."""
import argparse
import json
import time
from pathlib import Path

from .client import exercise
from .gateway import LocalServer


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", default=str(Path(".local") / "server"))
    parser.add_argument("--slot", default="demo")
    parser.add_argument("--port", type=int, default=8801)
    parser.add_argument("--demo", action="store_true", help="perform one real protocol upgrade and stop; never resets progress")
    args = parser.parse_args()
    server = LocalServer(args.data_dir, args.slot, 0 if args.demo else args.port)
    try:
        server.start()
        if args.demo:
            result = exercise(server.port)
            print(json.dumps(result, ensure_ascii=False, indent=2))
            return 0 if result["ok"] else 1
        print(json.dumps({"host": "127.0.0.1", "port": server.port, "slot": args.slot,
                          "client_access": "not_verified", "rules": "synthetic-v1"}), flush=True)
        while server.running:
            time.sleep(0.25)
    except KeyboardInterrupt:
        return 0
    finally:
        server.stop()


if __name__ == "__main__":
    raise SystemExit(main())
