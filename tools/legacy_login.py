"""Recreate the verified same-size login stub used by the NativeActivity helper."""

import hashlib
import os
from pathlib import Path
import tempfile

if __package__:
    from . import lz4opt, original_lua_bundle
else:
    import lz4opt
    import original_lua_bundle


LEGACY_STUB_SHA256 = "1a2d85bac440c0ba4e4dee021480ba24f85866c279bbd352e631773faf9c8f96"


def prepare_legacy_stub(bundle: Path, target: Path) -> None:
    if target.is_file() and hashlib.sha256(target.read_bytes()).hexdigest() == LEGACY_STUB_SHA256:
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".legacy-login-", dir=target.parent) as scratch:
        stub = Path(scratch) / target.name
        original_lua_bundle.patch_login_bundle(bundle.read_bytes(), original_lua_bundle.build_login_stub(),
                                               output=stub, compressor=lz4opt.fit_to_size)
        if hashlib.sha256(stub.read_bytes()).hexdigest() != LEGACY_STUB_SHA256:
            raise ValueError("generated legacy login stub differs from the frozen reference")
        os.replace(stub, target)
