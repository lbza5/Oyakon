#!/usr/bin/env python3
"""Wait for a fresh report from this exact simulator launch."""
import argparse
import json
import math
from pathlib import Path
import time


def wait_for_report(source, run_id, timeout=240, poll_interval=0.5):
    deadline = time.monotonic() + timeout
    while True:
        try:
            report = json.loads(Path(source).read_text(encoding="utf-8"))
        except (FileNotFoundError, json.JSONDecodeError):
            report = None
        if isinstance(report, dict) and report.get("runID") == run_id:
            if report.get("passed") is not True:
                raise ValueError("Playback failed: " + str(report.get("error") or report.get("reason") or report))
            seconds = report.get("playedSeconds")
            if (isinstance(seconds, bool) or not isinstance(seconds, (float, int))
                    or not math.isfinite(seconds) or seconds <= 2):
                raise ValueError("Playback report has no valid advancing video clock")
            return report
        if time.monotonic() >= deadline:
            raise TimeoutError("No fresh playback report for simulator run " + run_id)
        time.sleep(min(poll_interval, max(0, deadline - time.monotonic())))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--timeout", type=float, default=240)
    args = parser.parse_args()
    report = wait_for_report(args.source, args.run_id, args.timeout)
    args.destination.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("Fresh playback report:", report)


if __name__ == "__main__":
    main()
