"""Locations shared by the legacy host tests and the reproduction entry point."""

import os
import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SUPPORT = Path(os.environ.get('STARFALL_REPRO_SUPPORT', ROOT / 'build/repro-support'))


def lua_path(name: str) -> Path:
    binary = name.removesuffix('54').lower()
    return Path(os.environ.get(name) or shutil.which(name.lower()) or shutil.which(binary) or name)
