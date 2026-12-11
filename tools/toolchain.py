"""Find standard host executables used by the build and regression suite."""

import os
from pathlib import Path
import shutil


def java_command(name: str) -> str:
    home = os.environ.get("JAVA_HOME")
    if home:
        executable = Path(home) / "bin" / (name + ".exe" if os.name == "nt" else name)
        if executable.is_file():
            return str(executable)
        raise ValueError(f"{name} is missing from JAVA_HOME: {executable}")
    executable = shutil.which(name)
    if executable:
        return executable
    raise ValueError(f"Install a JDK and set JAVA_HOME or put {name} on PATH.")


def lua_command() -> str:
    override = os.environ.get("STARFALL_LUA")
    names = (override,) if override else ("lua5.4", "lua54", "lua")
    for name in names:
        if executable := shutil.which(name):
            return executable
    raise ValueError("Install Lua 5.4 and set STARFALL_LUA or put it on PATH.")
