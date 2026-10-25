import json
from pathlib import Path
import tempfile
import threading
import unittest

from wait_for_player_report import wait_for_report


class PlayerReportTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.report = Path(self.directory.name) / "player-qa.json"

    def write_report(self, **values):
        self.report.write_text(json.dumps(values), encoding="utf-8")

    def wait(self, timeout=0.08):
        return wait_for_report(self.report, "current-run", timeout, poll_interval=0.005)

    def test_stale_success_cannot_pass_a_new_provider_run(self):
        self.write_report(runID="old-reference-run", passed=True, playedSeconds=9)
        with self.assertRaises(TimeoutError):
            self.wait()

    def test_waits_for_a_fresh_atomic_report(self):
        self.write_report(runID="old-run", passed=True, playedSeconds=9)

        def publish():
            temporary = self.report.with_suffix(".tmp")
            temporary.write_text(json.dumps({
                "runID": "current-run", "passed": True, "playedSeconds": 3.5
            }), encoding="utf-8")
            temporary.replace(self.report)

        timer = threading.Timer(0.02, publish)
        timer.start()
        self.addCleanup(timer.join)
        self.assertEqual(self.wait(timeout=0.5)["playedSeconds"], 3.5)

    def test_current_provider_failure_is_reported_immediately(self):
        self.write_report(runID="current-run", passed=False, error="Provider unavailable")
        with self.assertRaisesRegex(ValueError, "Provider unavailable"):
            self.wait()

    def test_success_requires_real_finite_playback_progress(self):
        for seconds in [None, True, "3.5", 0, 2, float("nan"), float("inf")]:
            with self.subTest(seconds=seconds):
                self.write_report(runID="current-run", passed=True, playedSeconds=seconds)
                with self.assertRaises(ValueError):
                    self.wait()

    def test_missing_or_partial_report_never_passes(self):
        for contents in [None, "{", "[]"]:
            with self.subTest(contents=contents):
                if contents is not None:
                    self.report.write_text(contents, encoding="utf-8")
                with self.assertRaises(TimeoutError):
                    self.wait(timeout=0.02)


if __name__ == "__main__":
    unittest.main()
