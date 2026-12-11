import hashlib
import json

import pytest

from tools.archive_seed import RESPONSES, export_seed


def _archive(root, ret_code=0):
    responses = []
    for index, name in enumerate(RESPONSES, 1):
        body = f"raw-{name}".encode()
        relative = f"responses/{index:04d}_{name}.pb"
        target = root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(body)
        responses.append({
            "response": name,
            "ret_code": ret_code,
            "body_file": relative,
            "body_bytes": len(body),
            "body_sha256": hashlib.sha256(body).hexdigest(),
        })
    (root / "manifest.json").write_text(json.dumps({
        "resource_version": "134405862109014364",
        "responses": responses,
    }), encoding="utf-8")


def test_export_seed_preserves_only_successful_original_response_bytes(tmp_path):
    source = tmp_path / "source"
    output = tmp_path / "output"
    _archive(source)

    manifest = export_seed(source, output)

    assert manifest["resource_version"] == "134405862109014364"
    assert manifest["responses"] == list(RESPONSES)
    for name in RESPONSES:
        assert (output / f"{name}.pb").read_bytes() == f"raw-{name}".encode()
    assert not (output / "GetLimitChallengeInfoRsp.pb").exists()


def test_export_seed_rejects_error_responses_without_output(tmp_path):
    source = tmp_path / "source"
    _archive(source, ret_code=6201)

    with pytest.raises(ValueError, match="ret_code"):
        export_seed(source, tmp_path / "output")

    assert not (tmp_path / "output").exists()


def test_export_seed_includes_verified_home_scene_and_chapter(tmp_path):
    def extra(root, name, body):
        relative = f"responses/{name}.pb"
        target = root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(body)
        (root / "manifest.json").write_text(json.dumps({
            "resource_version": "134405862109014364",
            "responses": [{
                "response": name,
                "ret_code": 0,
                "body_file": relative,
                "body_bytes": len(body),
                "body_sha256": hashlib.sha256(body).hexdigest(),
            }],
        }), encoding="utf-8")

    source = tmp_path / "source"
    _archive(source)
    home = tmp_path / "home"
    extra(home, "GetSceneInfoRsp", b"home-scene-wire")
    chapter = tmp_path / "chapter"
    extra(chapter, "GetChapterStageRsp", b"chapter-wire")

    manifest = export_seed(source, tmp_path / "output", home_archive=home, chapter_archive=chapter)

    assert (tmp_path / "output" / "GetSceneInfoHomeRsp.pb").read_bytes() == b"home-scene-wire"
    assert (tmp_path / "output" / "GetChapterStageRsp.pb").read_bytes() == b"chapter-wire"
    assert manifest["responses"] == [*RESPONSES, "GetSceneInfoHomeRsp", "GetChapterStageRsp"]


def test_export_seed_extended_selects_by_request_body_and_optional_domains(tmp_path):
    def put(root, name, body, request_body, ret_code=0):
        manifest_path = root / "manifest.json"
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        relative = f"responses/extra_{len(manifest['responses'])}.pb"
        (root / relative).parent.mkdir(parents=True, exist_ok=True)
        (root / relative).write_bytes(body)
        manifest["responses"].append({
            "response": name,
            "ret_code": ret_code,
            "body_file": relative,
            "body_bytes": len(body),
            "body_sha256": hashlib.sha256(body).hexdigest(),
            "request_body_sha256": hashlib.sha256(request_body).hexdigest(),
        })
        manifest_path.write_text(json.dumps(manifest), encoding="utf-8")

    source = tmp_path / "source"
    _archive(source)
    put(source, "GetSceneInfoRsp", b"\x0a\x01\x01", b"\x0a\x01\x01")
    put(source, "GetSceneInfoRsp", b"home-wire", b"\x0a\x02\x02\x01")
    from tools.account_archive import integer
    for chapter in (50000101, 50000102, 50000103, 50000202):
        put(source, "GetChapterStageRsp", f"chapter-{chapter}".encode(), integer(1, chapter))
    for name in ("GetItemsRsp", "GetAllBadgesRsp", "GetCardAllTeamRsp", "GetAllCardFashionRsp"):
        put(source, name, f"raw-{name}".encode(), b"")
    put(source, "GetLimitChallengeInfoRsp", b"", b"", ret_code=6201)
    put(source, "GetShopInfoRsp", b"", b"", ret_code=1005)
    shop = tmp_path / "shop"
    shop.mkdir()
    (shop / "manifest.json").write_text(json.dumps({
        "resource_version": "134405862109014364",
        "responses": [],
    }), encoding="utf-8")
    put(shop, "GetShopInfoRsp", b"shop-wire", b"\x0a\x03\x01\x02\x07")

    manifest = export_seed(source, tmp_path / "output", extended_archive=source, shop_archive=shop)

    assert (tmp_path / "output" / "GetSceneInfoRsp.pb").read_bytes() == b"\x0a\x01\x01"
    assert (tmp_path / "output" / "GetSceneInfoHomeRsp.pb").read_bytes() == b"home-wire"
    for chapter in (50000101, 50000102, 50000103, 50000202):
        alias = "GetChapterStageRsp" if chapter == 50000101 else f"GetChapterStage{chapter}Rsp"
        assert (tmp_path / "output" / f"{alias}.pb").read_bytes() == f"chapter-{chapter}".encode()
    for name in ("GetItemsRsp", "GetAllBadgesRsp", "GetCardAllTeamRsp", "GetAllCardFashionRsp"):
        assert (tmp_path / "output" / f"{name}.pb").read_bytes() == f"raw-{name}".encode()
    assert (tmp_path / "output" / "GetShopInfoRsp.pb").read_bytes() == b"shop-wire"
    assert not (tmp_path / "output" / "GetLimitChallengeInfoRsp.pb").exists()
    assert manifest["skipped"] == [
        {"response": "GetLimitChallengeInfoRsp", "ret_code": 6201},
        {"response": "GetShopInfoRsp", "ret_code": 1005},
    ]
