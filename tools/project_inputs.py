"""Locations and identities of the checkout's fixed build inputs."""

import os
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RESOURCE_VERSION = "134405862109014364"
APK_NAME = "mumu-official-2.0.0-build23.apk"
APK_IDENTITY = (1703386193, "ab9a6977a701aa6e7c4bef8777d47f0dde18910cfff21d8bc88c73908cdeb7ad")
APK_MANIFEST = "base/official-build23/manifest.json"
BASE_ROOT = ROOT / "base/official-build23"
APK_MANIFEST_IDENTITY = (8777034, "34ead8158c3558d6576207f0236ffbfa54ed26af7efba32acc9beb3636ee3f93")
INVENTORY_SHA256 = "8d54314f153d7ab2a4164b4db3cb1c73a2183727db5c480ec8de7618d066e689"
FROZEN_STAGE = "frozen"
STAGE_MANIFEST = "staging-manifest.json"
LOGIN_BUNDLE = "Bundles/a3823a6ad7a5012068c80df2e86ebe11.bundle"
CACHE_ROOT = ROOT / ".local/inputs"
REFERENCE_ROOT = ROOT / ".local/reference"


def resource_root() -> Path:
    override = os.environ.get("STARFALL_RESOURCE_ROOT")
    return Path(override) if override else ROOT / "resources/game"


def base_root() -> Path:
    override = os.environ.get("STARFALL_BASE_ROOT")
    return Path(override) if override else BASE_ROOT
