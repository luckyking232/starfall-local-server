import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

import pytest


ROOT = Path(__file__).resolve().parents[1]
PUBLIC_FILES = {"index.html", "style.css", "app.js", "progress.json", "LICENSE"}


def test_cli_builds_the_real_site_without_packaging_other_files(tmp_path):
    output = tmp_path / "preview" / "starfall-standalone"
    run = subprocess.run(
        [sys.executable, "-m", "tools.build_site", "--output-dir", str(output)],
        cwd=ROOT, capture_output=True, text=True,
    )
    assert run.returncode == 0, run.stderr
    assert {p.relative_to(output).as_posix() for p in output.rglob("*")} == PUBLIC_FILES
    for name in PUBLIC_FILES - {"LICENSE"}:
        assert (output / name).read_bytes() == (ROOT / "site" / name).read_bytes()
    assert (output / "LICENSE").read_bytes() == (ROOT / "LICENSE").read_bytes()


def test_real_ledger_distinguishes_scope_and_historical_artefacts():
    from tools.build_site import validate_progress

    data = json.loads((ROOT / "site/progress.json").read_bytes())
    validate_progress(data)
    features = {item["id"]: item for item in data["features"]}
    records = {item["id"]: item for item in data["evidence"]}
    assert features["RUN-02"]["device"]["outcome"] == "verified"
    for identity in ("GAME-01", "GAME-02", "GAME-03"):
        assert features[identity]["implementation"] == "planned"
    assert records["mumu-navigation"]["result"] == "verified"
    assert records["mumu-early"]["result"] == "withdrawn"
    assert records["migration-build"]["kind"] == "build"


@pytest.fixture
def progress():
    evidence = [{
        "id": "test-device", "kind": "device", "result": "verified", "title": "Example device",
        "date": "2026-12-11", "summary": "Original navigation tapped on the installed build.",
        "details": [], "links": [{"label": "Acceptance", "url": "https://example.org/acceptance"}],
    }]
    features = [{
        "id": "RUN-02", "area": "client", "title": "Navigation", "implementation": "available",
        "summary": "Return to home", "keywords": ["castle"], "boundary": "Original navigation only.",
        "host": {"outcome": "pending", "summary": "Host replay pending.", "records": []},
        "device": {"outcome": "verified", "summary": "MuMu on Android 15.", "records": ["test-device"]},
    }]
    return {
        "schema_version": 1, "as_of": "2026-12-12",
        "milestone": {"summary": "Original home works", "boundary": "Home only", "resource_version": "X.1",
                      "package_name": "test.package"},
        "evidence": evidence, "features": features,
    }


@pytest.mark.parametrize("key", ["features", "evidence"])
def test_duplicate_ids_are_rejected(progress, key):
    from tools.build_site import validate_progress

    progress[key].append(progress[key][0])
    with pytest.raises(ValueError, match="duplicate"):
        validate_progress(progress)


@pytest.mark.parametrize("bad_url", [
    None, "", "javascript:alert(1)", "//example.org", "https://user:pass@example.org",
    "https://example.org\\@evil.org", "https://example.org\n/path", "https://example.org:foo",
    "https://example.org%20/path", "https://example.org</path", "https://1.2.3.999/path",
    "https://xn--a.example/path", "https://[fe80::1%25eth0]/path",
])
def test_unsafe_evidence_urls_are_rejected(progress, bad_url):
    from tools.build_site import validate_progress

    progress["evidence"][0]["links"][0]["url"] = bad_url
    with pytest.raises(ValueError, match="HTTPS URL"):
        validate_progress(progress)


@pytest.mark.parametrize("url", [
    "https://docs.example.org:8443/路径%20example?q=x%20y#示例",
    "https://192.0.2.1/path", "https://[2001:db8::1]/path",
])
def test_ordinary_https_evidence_urls_validate(progress, url):
    from tools.build_site import validate_progress

    progress["evidence"][0]["links"][0]["url"] = url
    validate_progress(progress)


def test_unparseable_evidence_link_keeps_the_card_readable(progress):
    node = shutil.which("node")
    if node is None:
        pytest.skip("this environment cannot run Node.js")
    evidence = progress["evidence"][0]
    evidence["links"].insert(0, {"label": "Malformed URL", "url": "https://example.org%20/path"})
    evidence["links"].insert(1, {"label": "Unsupported URL", "url": "javascript:alert(1)"})
    script = """
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const document = {
  getElementById: () => ({}),
  createElement: tag => ({tag, children: [], append(...nodes) { this.children.push(...nodes); }}),
};
const context = vm.createContext({
  document, URL, location: {hostname: "localhost"},
  fetch: () => new Promise(() => {}),
  record: JSON.parse(process.argv[1]),
});
vm.runInContext(fs.readFileSync("site/app.js", "utf8"), context);
const card = vm.runInContext("evidenceCard(record)", context);
assert.ok(card.children.some(node => node.textContent === context.record.title));
const links = card.children.find(node => node.className === "evidence-links").children;
assert.deepEqual(Array.from(links, node => [node.tag, node.textContent, node.href]), [
  ["span", "Malformed URL", undefined],
  ["span", "Unsupported URL", undefined],
  ["a", "Acceptance", "https://example.org/acceptance"],
]);
"""
    run = subprocess.run([node, "-e", script, json.dumps(evidence)], cwd=ROOT, capture_output=True, text=True)
    assert run.returncode == 0, run.stderr


@pytest.mark.parametrize("defect", ["missing", "unknown", "wrong_scope", "withdrawn", "missing_link"])
def test_verified_claim_needs_live_evidence_for_its_scope(progress, defect):
    from tools.build_site import validate_progress

    if defect == "missing":
        progress["features"][0]["device"]["records"] = []
    elif defect == "unknown":
        progress["features"][0]["device"]["records"] = ["unpublished"]
    elif defect == "wrong_scope":
        progress["evidence"][0]["kind"] = "host"
    elif defect == "withdrawn":
        progress["evidence"][0]["result"] = "withdrawn"
    elif defect == "missing_link":
        progress["evidence"][0]["links"] = []
    with pytest.raises(ValueError, match="evidence"):
        validate_progress(progress)


@pytest.mark.parametrize(("path", "value"), [
    (("schema_version",), True), (("as_of",), "2026-13-01"), (("features",), {}),
    (("features", 0, "area"), []), (("features", 0, "implementation"), "complete"),
    (("features", 0, "keywords"), "home"), (("features", 0, "boundary"), " "),
    (("features", 0, "host", "outcome"), {}), (("features", 0, "device", "records"), [True]),
])
def test_invalid_progress_fields_report_validation_failure(progress, path, value):
    from tools.build_site import validate_progress

    item = progress
    for component in path[:-1]:
        item = item[component]
    item[path[-1]] = value
    with pytest.raises(ValueError):
        validate_progress(progress)


@pytest.fixture
def source(tmp_path, progress):
    root = tmp_path / "checkout"
    (root / "site").mkdir(parents=True)
    for name in PUBLIC_FILES - {"progress.json", "LICENSE"}:
        (root / "site" / name).write_text("example", encoding="utf-8")
    (root / "site" / "progress.json").write_text(json.dumps(progress), encoding="utf-8")
    (root / "site" / "extra.log").write_text("private", encoding="utf-8")
    (root / "LICENSE").write_text("MIT", encoding="utf-8")
    return root


def test_builder_validates_before_creating_output(source, tmp_path):
    from tools.build_site import build_site

    (source / "site/progress.json").write_text("{}", encoding="utf-8")
    output = tmp_path / "site-output"
    with pytest.raises(ValueError):
        build_site(output, root=source)
    assert not output.exists()


@pytest.mark.parametrize("relative", [".", "site", "site/generated", "LICENSE", "resources/game", ".git/demo"])
def test_builder_refuses_to_write_over_inputs(source, relative):
    from tools.build_site import build_site

    with pytest.raises(ValueError, match="overlap"):
        build_site(source / relative, root=source)
    assert not (source / "site/deployment.json").exists()


@pytest.mark.skipif(os.name != "nt", reason="uses Windows case-insensitive paths")
def test_builder_refuses_alias_of_source_directory(source):
    from tools.build_site import build_site

    with pytest.raises(ValueError, match="overlap"):
        build_site(source / "SITE" / "generated", root=source)
    assert not (source / "site/generated").exists()


def test_builder_refuses_redirect_into_source_tree(source, tmp_path):
    from tools.build_site import build_site

    redirect = tmp_path / "redirect"
    try:
        redirect.symlink_to(source / "site", target_is_directory=True)
    except OSError:
        pytest.skip("this environment cannot create directory symlinks")
    with pytest.raises(ValueError, match="redirected path"):
        build_site(redirect / "generated", root=source)
    assert not (source / "site/generated").exists()


def test_builder_refuses_preexisting_output_and_keeps_its_files(source, tmp_path):
    from tools.build_site import build_site

    output = tmp_path / "already-present"
    output.mkdir()
    previous = output / "some-private-file"
    previous.write_bytes(b"keep this")
    with pytest.raises(ValueError, match="already exists"):
        build_site(output, root=source)
    assert list(output.iterdir()) == [previous]
    assert previous.read_bytes() == b"keep this"


def test_builder_emits_only_explicit_deployment_metadata(source, tmp_path):
    from tools.build_site import build_site

    sha = "0123456789abcdef" * 2 + "01234567"
    output = tmp_path / "artifact"
    build_site(output, root=source, source_sha=sha, run_id="1234")
    assert {p.name for p in output.iterdir()} == PUBLIC_FILES | {"deployment.json"}
    assert json.loads((output / "deployment.json").read_bytes()) == {
        "source_sha": sha, "run_url": "https://github.com/luckyking232/starfall-standalone/actions/runs/1234",
    }


@pytest.mark.parametrize(("sha", "run_id"), [("bad", "1234"), ("a" * 40, "not numeric"), ("a" * 40, None)])
def test_builder_does_not_publish_untrusted_deployment_metadata(source, tmp_path, sha, run_id):
    from tools.build_site import build_site

    output = tmp_path / "artifact"
    with pytest.raises(ValueError, match="deployment metadata"):
        build_site(output, root=source, source_sha=sha, run_id=run_id)
    assert not output.exists()
