"""Compose the local account runtime as one plain APK resource."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def literal(text: str) -> str:
    equals = ""
    while "]" + equals + "]" in text:
        equals += "="
    return "[" + equals + "[" + text + "]" + equals + "]"


def compose(runtime: Path, seed: Path) -> bytes:
    seed_text = seed.read_text(encoding="utf-8")
    if not isinstance(json.loads(seed_text), dict):
        raise ValueError("local seed must be a JSON object")
    sources = {name: (runtime / (name + ".lua")).read_text(encoding="utf-8") for name in
               ("StandaloneJson", "PackedStore", "StandaloneBootstrap")}
    def module(name: str) -> str:
        return "(function()\n" + sources[name] + "\nend)()"
    source = '''local root = CS.UnityEngine.Application.persistentDataPath
local standalone = root .. "/StarfallStandalone/"
local function mkdir(path)
  return CS.System.IO.Directory.CreateDirectory(path) ~= nil
end
mkdir(standalone .. "diagnostics")
local function trace(message)
  local file = io.open(standalone .. "diagnostics/lua.log", "a")
  if file then file:write(message .. "\\n"); file:close() end
end
trace("entry packed")
local ok, failure = xpcall(function()
  CS.xasset.Assets.Updatable = false
  CS.SDKManager.Instance.UseSDK = false
  require("LoginMgr")
  require("LoginData")
  require("LoginService")
'''
    source += "  local json = " + module("StandaloneJson") + "\n"
    source += "  local seed = json.decode(" + literal(seed_text) + ")\n"
    source += "  local Store = " + module("PackedStore") + "\n"
    source += "  local store = Store.new(root, json, seed, mkdir)\n"
    source += "  local Bootstrap = " + module("StandaloneBootstrap") + "\n"
    source += '''  Bootstrap.install(store, trace)
end, debug.traceback)
if not ok then
  trace("entry-error " .. tostring(failure))
  error(failure, 0)
end
'''
    return source.encode("utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runtime", type=Path, default=ROOT / "runtime")
    parser.add_argument("--seed", type=Path, default=ROOT / "config/local-seed.json")
    parser.add_argument("--output", type=Path, default=ROOT / ".local/packed-build/standalone.lua")
    args = parser.parse_args()
    payload = compose(args.runtime, args.seed)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(payload)
    print(f"Composed {len(payload)} bytes: {args.output}")


if __name__ == "__main__":
    main()
