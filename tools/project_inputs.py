"""Locations and identities of the checkout's fixed build inputs."""

import os
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RESOURCE_VERSION = "134405862109014364"
APK_NAME = "mumu-official-2.0.0-build23.apk"
APK_IDENTITY = (1703386193, "ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad")
APK_MANIFEST = "base/official-build23/manifest.json"
INVENTORY_SHA256 = "6392921a571e687e9d166adb6035d65ee124e8f42820a437228ad2c74bc881fc"
FROZEN_STAGE = "frozen"
STAGE_MANIFEST = "staging-manifest.json"
LOGIN_BUNDLE = "Bundles/a3823a6ad7a5012068c80df2e86ebe11.bundle"
CACHE_ROOT = ROOT / ".local/inputs"
REFERENCE_ROOT = ROOT / ".local/reference"


def resource_root() -> Path:
    override = os.environ.get("STARFALL_RESOURCE_ROOT")
    return Path(override).resolve() if override else ROOT / "resources/game"
