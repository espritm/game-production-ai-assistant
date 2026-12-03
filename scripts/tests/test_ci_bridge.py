import copy
import importlib.util
import unittest
import os
import tempfile
from unittest.mock import patch
from pathlib import Path

spec = importlib.util.spec_from_file_location("ci_bridge", Path(__file__).parents[1] / "ci_bridge.py")
bridge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bridge)


class PRValidationTests(unittest.TestCase):
    def setUp(self):
        self.sha = "a" * 40
        self.pr = {"state": "open", "draft": False, "mergeable": True, "merge_commit_sha": "b" * 40,
                   "head": {"sha": self.sha}, "base": {"sha": "c" * 40, "ref": "dev",
                   "repo": {"full_name": bridge.SOURCE}}}

    def test_exact_reviewed_merge_is_accepted(self):
        self.assertEqual(bridge.validate_pr(self.pr, self.sha), ("b" * 40, "c" * 40))

    def test_changed_draft_closed_conflicting_or_wrong_target_is_rejected(self):
        for key, value in (("draft", True), ("state", "closed"), ("mergeable", None),
                           ("mergeable", False), ("merge_commit_sha", None)):
            pr = copy.deepcopy(self.pr)
            pr[key] = value
            with self.assertRaises(ValueError):
                bridge.validate_pr(pr, self.sha)
        for field, value in (("ref", "other"), ("repo", {"full_name": "other/repo"})):
            pr = copy.deepcopy(self.pr)
            pr["base"][field] = value
            with self.assertRaises(ValueError):
                bridge.validate_pr(pr, self.sha)
        with self.assertRaises(ValueError):
            bridge.validate_pr(self.pr, "d" * 40)

    def test_only_completed_success_can_unlock_merge(self):
        for conclusion in ("failure", "cancelled", "skipped", "timed_out", None):
            self.assertFalse(bridge.run_succeeded({"status": "completed", "conclusion": conclusion}))
        self.assertFalse(bridge.run_succeeded({"status": "in_progress", "conclusion": "success"}))
        self.assertTrue(bridge.run_succeeded({"status": "completed", "conclusion": "success"}))

    def test_summary_exposes_native_checks_and_final_result(self):
        report = bridge.summary({"html_url": "https://example.invalid/run", "status": "completed",
                                 "conclusion": "failure"}, [{"name": "UE 5.8", "status": "completed",
                                 "conclusion": "failure", "steps": [{"name": "Native tests", "status": "completed",
                                 "conclusion": "failure"}]}])
        self.assertIn("UE 5.8", report)
        self.assertIn("Native tests", report)
        self.assertIn("failure", report)

    def exercise_bridge(self, conclusion="success", change_base=False):
        statuses = []
        pr_reads = []

        def fake_api(repo, path, token, body=None):
            if path.startswith("pulls/"):
                pr = copy.deepcopy(self.pr)
                if pr_reads and change_base:
                    pr["base"]["sha"] = "d" * 40
                pr_reads.append(True)
                return pr
            if path.startswith("statuses/"):
                statuses.append(body["state"])
                return {}
            if path.endswith("dispatches"):
                self.assertEqual(body["inputs"]["merge_sha"], "b" * 40)
                return None
            run = {"id": 12, "display_title": "PR 1 / 123-1", "status": "completed",
                   "conclusion": conclusion, "html_url": "https://example.invalid/build"}
            if "/jobs?" in path:
                return {"jobs": []}
            if "/runs?" in path:
                return {"workflow_runs": [run]}
            raise AssertionError(path)

        with tempfile.TemporaryDirectory() as folder:
            env = {"GITHUB_REF": "refs/heads/main", "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "1",
                   "SOURCE_SHA": self.sha, "PR_NUMBER": "1", "BUILD_DISPATCH_TOKEN": "fixture-dispatch",
                   "GITHUB_TOKEN": "fixture-status", "GITHUB_STEP_SUMMARY": str(Path(folder) / "summary.md")}
            with patch.dict(os.environ, env), patch.object(bridge, "api", side_effect=fake_api):
                if conclusion != "success" or change_base:
                    with self.assertRaises(RuntimeError):
                        bridge.main("pr")
                else:
                    bridge.main("pr")
        return statuses

    def test_completed_private_failure_marks_required_status_failed(self):
        self.assertEqual(self.exercise_bridge("failure"), ["pending", "failure"])

    def test_base_change_during_build_cannot_unlock_merge(self):
        self.assertEqual(self.exercise_bridge(change_base=True), ["pending", "failure"])

    def test_exact_success_unlocks_merge_after_private_completion(self):
        self.assertEqual(self.exercise_bridge(), ["pending", "success"])


if __name__ == "__main__":
    unittest.main()
