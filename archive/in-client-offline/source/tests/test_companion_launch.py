from pathlib import Path
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
ANDROID = "{http://schemas.android.com/apk/res/android}"


def test_manifest_declares_only_the_game_packages_for_launch_visibility():
    manifest = ET.parse(ROOT / "companion" / "app" / "src" / "main" / "AndroidManifest.xml").getroot()
    declared = {
        element.attrib[ANDROID + "name"]
        for queries in manifest.findall("queries")
        for element in queries.findall("package")
    }
    assert declared == {
        "cn.haoplay.game.and.elpis",
        "cn.haoplay.game.and.elpis.offline",
    }
