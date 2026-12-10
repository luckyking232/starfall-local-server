import importlib.util
import json
import re
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class ProgressSiteTests(unittest.TestCase):
    def generator(self):
        path = ROOT / "tools/build_site.py"
        self.assertTrue(path.is_file(), "progress generator has not been implemented")
        spec = importlib.util.spec_from_file_location("build_site", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def data(self):
        return {
            "schema_version": 1,
            "project": {"name": "星落本地服务端", "repository": "https://github.com/luckyking232/starfall-local-server"},
            "features": [{"id": "FND-01", "title": "事务核心", "area": "foundation", "status": "in_progress", "owner": None, "issue": None, "pull_request": None, "evidence": [], "blocker": ""}],
        }

    def test_valid_unassigned_work_is_accepted(self):
        self.generator().validate_progress(self.data())

    def test_duplicate_and_incomplete_records_are_rejected(self):
        module = self.generator()
        data = self.data()
        data["features"].append(dict(data["features"][0]))
        with self.assertRaises(ValueError):
            module.validate_progress(data)
        data = self.data()
        del data["features"][0]["evidence"]
        with self.assertRaises(ValueError):
            module.validate_progress(data)

    def test_verified_claim_requires_evidence_and_original_client_scope(self):
        module = self.generator()
        data = self.data()
        data["features"][0]["status"] = "automated_verified"
        with self.assertRaises(ValueError):
            module.validate_progress(data)
        data["features"][0]["evidence"] = ["https://github.com/luckyking232/starfall-local-server/actions/runs/1"]
        module.validate_progress(data)
        data["features"][0].update(id="ACCESS-01", area="access", status="device_verified")
        with self.assertRaises(ValueError):
            module.validate_progress(data)

    def test_fake_completion_percentage_and_unsafe_links_are_rejected(self):
        module = self.generator()
        data = self.data()
        data["completion_percent"] = 90
        with self.assertRaises(ValueError):
            module.validate_progress(data)
        data = self.data()
        data["features"][0]["issue"] = "javascript:alert(1)"
        with self.assertRaises(ValueError):
            module.validate_progress(data)

    def test_build_embeds_exact_version_and_escapes_public_data(self):
        module = self.generator()
        data = self.data()
        data["features"][0]["title"] = "<script>alert(1)</script>"
        with tempfile.TemporaryDirectory() as temporary:
            source = Path(temporary) / "progress.json"
            source.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
            target = Path(temporary) / "page"
            index = module.build_site(source, target, commit="a" * 40, branch="test", run_url="https://github.com/luckyking232/starfall-local-server/actions/runs/1")
            html = index.read_text(encoding="utf-8")
            self.assertIn("a" * 40, html)
            self.assertIn("test", html)
            self.assertNotIn("<script>alert(1)</script>", html)
            self.assertTrue((target / "app.js").is_file())
            self.assertTrue((target / "style.css").is_file())
            self.assertEqual(json.loads((target / "progress.json").read_text(encoding="utf-8"))["features"], data["features"])

    def test_template_markers_in_feature_text_remain_literal(self):
        module = self.generator()
        data = self.data()
        data["features"][0]["title"] = "Literal {{BRANCH}} {{COMMIT}}"
        with tempfile.TemporaryDirectory() as temporary:
            source = Path(temporary) / "source.json"
            source.write_text(json.dumps(data), encoding="utf-8")
            page = module.build_site(source, Path(temporary) / "site", branch="test", commit="abc")
            embedded = re.search(r'<script type="application/json" id="progress-data">(.*?)</script>', page.read_text(encoding="utf-8"), re.S)
            self.assertEqual(json.loads(embedded.group(1))["features"], data["features"])


if __name__ == "__main__":
    unittest.main()
