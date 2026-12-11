"""星落离线桥伴侣应用（companion/）的静态与集成验证。

覆盖：
- 打包进 APK 的 updateinfo.json 与 resources/ 源字节一致；
- AndroidManifest 包名/权限/服务声明符合约束（独立包名、不仿冒原游戏）；
- tools/vendor 新增 SDK 组件按固定版本与哈希登记；
- 主机侧 JVM 测试（TCP 引擎/SNI/HTTP/TLS）全部通过。
"""

import hashlib
import json
import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COMPANION = ROOT / "companion"
UPDATEINFO_SRC = ROOT / "resources" / "134405862109014364" / "updateinfo.json"
UPDATEINFO_ASSET = COMPANION / "app" / "src" / "main" / "assets" / "updateinfo.json"
MANIFEST = COMPANION / "app" / "src" / "main" / "AndroidManifest.xml"
VENDOR_MANIFEST = ROOT / "tools" / "vendor-manifest.json"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def test_updateinfo_asset_matches_resources():
    assert UPDATEINFO_ASSET.is_file(), "缺少资产副本，请先运行 tools/build-companion.sh"
    assert sha256(UPDATEINFO_ASSET) == sha256(UPDATEINFO_SRC)


def test_manifest_independent_package_and_vpn_service():
    text = MANIFEST.read_text(encoding="utf-8")
    assert 'package="dev.fallstar.offline.bridge"' in text
    assert "cn.haoplay" not in text.split('package=')[1].split("\n")[0]
    assert "android.net.VpnService" in text
    assert "android.permission.BIND_VPN_SERVICE" in text
    assert 'android:exported="false"' in text
    # 用户显式授权由 MainActivity 中 VpnService.prepare() 发起
    activity = (COMPANION / "app" / "src" / "main" / "java" / "dev" / "fallstar"
                / "offline" / "bridge" / "MainActivity.java").read_text(encoding="utf-8")
    assert "VpnService.prepare" in activity


def test_tls_cert_asset_present():
    p12 = COMPANION / "app" / "src" / "main" / "assets" / "bridge_tls.p12"
    assert p12.is_file() and p12.stat().st_size > 1000


def test_vendor_manifest_sdk_entries():
    manifest = json.loads(VENDOR_MANIFEST.read_text(encoding="utf-8"))
    for key in ("android_sdk_build_tools_35", "android_sdk_platform_35"):
        entry = manifest[key]
        assert entry["url"].startswith("https://dl.google.com/android/repository/")
        archive = ROOT / entry["archive"]
        assert archive.is_file(), f"缺少归档 {archive}"
        assert archive.stat().st_size == entry["size"]
        assert sha256(archive) == entry["sha256"]


def git_bash() -> str:
    candidates = [
        os.environ.get("GIT_BASH", ""),
        r"C:\Program Files\Git\bin\bash.exe",
        r"C:\Program Files (x86)\Git\bin\bash.exe",
    ]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return candidate
    raise RuntimeError("Set GIT_BASH to the Git for Windows bash.exe")


def test_host_java_tests_pass():
    script = COMPANION / "tests" / "run-host-tests.sh"
    result = subprocess.run(
        [git_bash(), script.as_posix()],
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=600,
        env={**os.environ},
    )
    assert result.returncode == 0, f"主机测试失败：\n{result.stdout}\n{result.stderr}"
    assert "FAIL" not in result.stdout
