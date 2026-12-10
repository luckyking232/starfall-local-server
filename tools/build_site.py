"""Validate public work records and build the versioned static progress site."""
import argparse
import html
import json
import re
import shutil
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
STATUSES = {"planned", "in_progress", "review", "automated_verified", "device_verified", "blocked"}
REQUIRED = {"id", "title", "area", "status", "owner", "issue", "pull_request", "evidence", "blocker"}


def _link(value):
    if value is None or value == "":
        return
    if not isinstance(value, str):
        raise ValueError("links must be strings")
    parsed = urlsplit(value)
    if parsed.scheme not in {"http", "https"} or not parsed.hostname or parsed.username or parsed.password:
        raise ValueError("public links must be credential-free HTTP(S) URLs")


def validate_progress(data):
    if not isinstance(data, dict) or data.get("schema_version") != 1:
        raise ValueError("unsupported progress schema")
    if any("percent" in key.lower() for key in data):
        raise ValueError("RPC counts cannot be presented as game completion percentages")
    project = data.get("project")
    if not isinstance(project, dict) or not project.get("name"):
        raise ValueError("project name is required")
    _link(project.get("repository"))
    if not project.get("repository"):
        raise ValueError("project repository is required")
    features = data.get("features")
    if not isinstance(features, list) or not features:
        raise ValueError("feature records are required")
    seen = set()
    for feature in features:
        if not isinstance(feature, dict) or not REQUIRED <= feature.keys():
            raise ValueError("incomplete feature record")
        identity = feature["id"]
        if not isinstance(identity, str) or not re.fullmatch(r"[A-Z][A-Z0-9]*-\d+", identity) or identity in seen:
            raise ValueError("invalid or duplicate feature ID")
        seen.add(identity)
        if feature["status"] not in STATUSES or feature["area"] not in {"foundation", "access", "gameplay"}:
            raise ValueError("unknown feature status or area")
        if not isinstance(feature["title"], str) or not feature["title"] or not isinstance(feature["blocker"], str):
            raise ValueError("feature text is invalid")
        if feature["owner"] is not None and not isinstance(feature["owner"], str):
            raise ValueError("owner must be a login or null")
        _link(feature["issue"])
        _link(feature["pull_request"])
        if not isinstance(feature["evidence"], list):
            raise ValueError("evidence must be a list")
        for evidence in feature["evidence"]:
            _link(evidence)
            if not evidence:
                raise ValueError("empty evidence")
        if feature["status"] in {"automated_verified", "device_verified"} and not feature["evidence"]:
            raise ValueError("a verification claim requires evidence")
        if feature["area"] == "access" and feature["status"] == "device_verified":
            conditions = feature.get("client_evidence", {})
            if not re.fullmatch(r"[a-f0-9]{64}", conditions.get("original_apk_sha256", "")) or any(
                conditions.get(key) is not True for key in ("resources_unchanged", "cold_start", "official_network_unavailable")
            ):
                raise ValueError("original-client acceptance requires its own evidence and conditions")
        if feature["status"] == "blocked" and not feature["blocker"]:
            raise ValueError("blocked work requires a concrete reason")


def build_site(source, output, *, commit="local", branch="local", run_url=""):
    data = json.loads(Path(source).read_text(encoding="utf-8"))
    validate_progress(data)
    _link(run_url)
    data["build"] = {"commit": commit, "branch": branch, "run_url": run_url}
    output = Path(output)
    output.mkdir(parents=True, exist_ok=True)
    encoded = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    safe_json = encoded.replace("&", "\\u0026").replace("<", "\\u003c").replace(">", "\\u003e")
    template = (ROOT / "site/index.html").read_text(encoding="utf-8")
    template = template.replace("{{COMMIT}}", html.escape(commit)).replace("{{BRANCH}}", html.escape(branch))
    template = template.replace("{{PROGRESS_JSON}}", safe_json)
    (output / "index.html").write_text(template, encoding="utf-8")
    (output / "progress.json").write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    for filename in ("style.css", "app.js"):
        shutil.copyfile(ROOT / "site" / filename, output / filename)
    (output / ".nojekyll").touch()
    return output / "index.html"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", default=str(ROOT / "progress/features.json"))
    parser.add_argument("--output", default=str(ROOT / "build/site"))
    parser.add_argument("--commit", default="local")
    parser.add_argument("--branch", default="local")
    parser.add_argument("--run-url", default="")
    args = parser.parse_args()
    print(build_site(args.source, args.output, commit=args.commit, branch=args.branch, run_url=args.run_url))


if __name__ == "__main__":
    main()
