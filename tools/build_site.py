"""Validate the progress and task ledgers and stage a narrow GitHub Pages artifact."""

import argparse
from datetime import date
from ipaddress import IPv4Address, IPv6Address
import json
from pathlib import Path
import re
from urllib.parse import urlsplit

from . import project_inputs
from .apk_directory import checked_path, separate_output
from .task_page import TASK_DOCUMENT_LINKS, TASK_SOURCE, render_task_page


ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = "https://github.com/luckyking232/starfall-standalone"
SITE_FILES = ("index.html", "style.css", "app.js", "progress.json", "tasks.js")
AREAS = {"install", "profile", "client", "members", "combat", "growth", "other", "build"}
IMPLEMENTATIONS = {"available", "implemented", "planned"}
EVIDENCE_KINDS = {"source", "host", "build", "device"}
EVIDENCE_RESULTS = {"verified", "withdrawn", "pending"}
OUTCOMES = {"verified", "pending", "not_applicable"}
# Ordinary DNS labels avoid WHATWG's separate IDNA and legacy IPv4 parsing rules.
DNS_LABEL = r"(?!xn--)[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?"
DNS_HOST = re.compile(rf"(?:{DNS_LABEL}\.)*(?=[a-z]){DNS_LABEL}\.?", re.ASCII)


def _fields(value, names, label):
    if not isinstance(value, dict) or value.keys() != set(names.split()):
        raise ValueError(f"{label} has missing or unknown fields")


def _text(value, label):
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"{label} must be nonempty text")


def _text_list(value, label):
    if not isinstance(value, list):
        raise ValueError(f"{label} must be a list")
    for item in value:
        _text(item, label)


def _date(value, label):
    _text(value, label)
    try:
        if date.fromisoformat(value).isoformat() == value:
            return
    except ValueError:
        pass
    raise ValueError(f"{label} must be a calendar date in YYYY-MM-DD format")


def _choice(value, choices, label):
    if not isinstance(value, str) or value not in choices:
        raise ValueError(f"unknown {label}: {value!r}")


def _link_url(value):
    message = "evidence link must be a credential-free HTTPS URL with an ordinary DNS name or IP address"
    if not isinstance(value, str) or re.search(r"[\\\s\x00-\x1f\x7f]", value):
        raise ValueError(message)
    try:
        url = urlsplit(value)
        url.port  # Validate an explicit port before allowing the browser to use the link.
        if url.scheme != "https" or not url.netloc.isascii() or "@" in url.netloc:
            raise ValueError(message)
        host = url.hostname or ""
        if url.netloc.startswith("["):
            if "%" in host:
                raise ValueError(message)
            IPv6Address(host)
        elif not DNS_HOST.fullmatch(host):
            IPv4Address(host)
    except ValueError:
        raise ValueError(message) from None


def _index_records(rows, pattern, label):
    if not isinstance(rows, list) or not rows:
        raise ValueError(f"{label} records must be a nonempty list")
    indexed = {}
    for row in rows:
        identity = row.get("id") if isinstance(row, dict) else None
        if not isinstance(identity, str) or not re.fullmatch(pattern, identity):
            raise ValueError(f"invalid {label} ID: {identity!r}")
        if identity in indexed:
            raise ValueError(f"duplicate {label} ID: {identity}")
        indexed[identity] = row
    return indexed


def _validate_evidence(record):
    label = f"evidence {record['id']}"
    _fields(record, "id kind result title date summary details links", label)
    _choice(record["kind"], EVIDENCE_KINDS, f"{label} kind")
    _choice(record["result"], EVIDENCE_RESULTS, f"{label} result")
    _date(record["date"], f"{label} date")
    _text(record["title"], f"{label} title")
    _text(record["summary"], f"{label} summary")
    _text_list(record["details"], f"{label} details")
    links = record["links"]
    if not isinstance(links, list) or (record["result"] != "pending" and not links):
        raise ValueError(f"{label} requires public links for recorded results")
    for link in links:
        _fields(link, "label url", f"{label} link")
        _text(link["label"], f"{label} link label")
        _link_url(link["url"])


def _validate_check(check, kinds, evidence, label):
    _fields(check, "outcome summary records", label)
    _choice(check["outcome"], OUTCOMES, f"{label} outcome")
    _text(check["summary"], f"{label} summary")
    references = check["records"]
    _text_list(references, f"{label} evidence IDs")
    if len(references) != len(set(references)):
        raise ValueError(f"{label} has duplicate evidence IDs")
    records = []
    for reference in references:
        if reference not in evidence or evidence[reference]["kind"] not in kinds:
            raise ValueError(f"{label} has unknown or out-of-scope evidence: {reference}")
        records.append(evidence[reference])
    if check["outcome"] == "verified" and not any(record["result"] == "verified" for record in records):
        raise ValueError(f"{label} verification requires evidence of a passed result")


def validate_progress(data):
    _fields(data, "schema_version as_of milestone evidence features", "progress data")
    if type(data["schema_version"]) is not int or data["schema_version"] != 1:
        raise ValueError("unsupported progress schema")
    _date(data["as_of"], "progress date")
    milestone = data["milestone"]
    _fields(milestone, "summary boundary resource_version package_name", "milestone")
    for key, value in milestone.items():
        _text(value, f"milestone {key}")
    evidence = _index_records(data["evidence"], r"[a-z][a-z0-9-]*", "evidence")
    features = _index_records(data["features"], r"[A-Z][A-Z0-9]*-[0-9]+", "feature")
    for record in evidence.values():
        _validate_evidence(record)
    for identity, feature in features.items():
        _fields(feature, "id area title implementation summary keywords boundary host device", identity)
        _choice(feature["area"], AREAS, f"{identity} area")
        _choice(feature["implementation"], IMPLEMENTATIONS, f"{identity} implementation")
        for key in ("title", "summary", "boundary"):
            _text(feature[key], f"{identity} {key}")
        _text_list(feature["keywords"], f"{identity} keywords")
        _validate_check(feature["host"], {"source", "host", "build"}, evidence, f"{identity} host")
        _validate_check(feature["device"], {"device"}, evidence, f"{identity} device")
        host, device = feature["host"]["outcome"], feature["device"]["outcome"]
        if feature["implementation"] == "available" and device != "verified":
            raise ValueError(f"{identity} availability requires verified device evidence")
        if feature["implementation"] == "planned" and "verified" in (host, device):
            raise ValueError(f"{identity} is planned and cannot claim verified evidence")


def build_site(output, *, root=ROOT, source_sha=None, run_id=None):
    root = checked_path(Path(root))
    protected = tuple(root / name for name in ("site", "docs", "LICENSE", ".git", "resources",
                                               Path(project_inputs.APK_MANIFEST).parent))
    protected += (project_inputs.base_root(), project_inputs.resource_root())

    def site_output(path: Path) -> Path:
        for source in dict.fromkeys(protected):
            path = separate_output(checked_path(source), path, "site output")
        return path

    output = site_output(Path(output))
    sources = {name: root / "site" / name for name in SITE_FILES}
    sources["LICENSE"] = root / "LICENSE"
    files = {}
    for name, source in sources.items():
        source = checked_path(source)
        if not source.is_file():
            raise ValueError(f"missing site input: {source}")
        files[name] = source.read_bytes()
    validate_progress(json.loads(files["progress.json"].decode("utf-8")))

    if source_sha is not None or run_id is not None:
        if (not isinstance(source_sha, str) or not re.fullmatch(r"[0-9a-f]{40}", source_sha)
                or not isinstance(run_id, str) or not re.fullmatch(r"[1-9][0-9]*", run_id)):
            raise ValueError("deployment metadata requires a source SHA and a numeric Actions run ID")
        files["deployment.json"] = (json.dumps({
            "source_sha": source_sha, "run_url": f"{REPOSITORY}/actions/runs/{run_id}",
        }, indent=2) + "\n").encode("utf-8")

    task_docs = {}
    for filename, _ in TASK_DOCUMENT_LINKS:
        doc_path = checked_path(root / "docs" / filename)
        if not doc_path.is_file():
            raise ValueError(f"missing site input: {doc_path}")
        task_docs[filename] = doc_path
    files["tasks.html"] = render_task_page(
        task_docs[TASK_SOURCE].read_text(encoding="utf-8"), repository=REPOSITORY, ref=source_sha or "main",
    ).encode("utf-8")

    try:
        output = site_output(output)
        output.mkdir(parents=True, exist_ok=False)
    except FileExistsError as error:
        raise ValueError(f"site output already exists: {output}") from error
    for name, content in files.items():
        with site_output(output / name).open("xb") as destination:
            destination.write(content)
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, required=True, help="a new directory for the Pages artifact")
    parser.add_argument("--source-sha", help="the checked source commit, for Pages deployment metadata")
    parser.add_argument("--run-id", help="the publishing workflow's numeric run ID")
    args = parser.parse_args()
    try:
        print(build_site(args.output_dir, source_sha=args.source_sha, run_id=args.run_id))
    except (ValueError, OSError) as error:
        parser.exit(1, f"build_site: {error}\n")


if __name__ == "__main__":
    main()
