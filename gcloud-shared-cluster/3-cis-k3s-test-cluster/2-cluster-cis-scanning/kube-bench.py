#!/usr/bin/env python3
"""Summarize a kube-bench JSON report into a human-readable text report.

Usage:
    kube-bench.py <path-to-kube-bench.json-or-its-directory> [-o OUTPUT]
"""
import argparse
import json
import sys
from pathlib import Path


def load_report(path: Path) -> dict:
    if path.is_dir():
        path = path / "kube-bench.json"
    return json.loads(path.read_text())


def format_summary(report: dict) -> str:
    totals = report["Totals"]
    lines = [
        "kube-bench summary",
        "===================",
        f"pass={totals['total_pass']} fail={totals['total_fail']} "
        f"warn={totals['total_warn']} info={totals['total_info']}",
        "",
    ]

    for control in report["Controls"]:
        lines.append(
            f"[{control['node_type']}] {control['id']} {control['text']} "
            f"({control['version']})"
        )
        lines.append(
            f"  pass={control['total_pass']} fail={control['total_fail']} "
            f"warn={control['total_warn']} info={control['total_info']}"
        )

        failures = [
            result
            for test in control["tests"]
            for result in test["results"]
            if result["status"] == "FAIL"
        ]
        for result in failures:
            lines.append(f"  FAIL {result['test_number']}: {result['test_desc']}")
            remediation = result.get("remediation", "").strip().splitlines()
            if remediation:
                lines.append(f"       remediation: {remediation[0]}")
        lines.append("")

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "report", type=Path, help="kube-bench.json file, or the directory containing it"
    )
    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        default=None,
        help="write the summary here instead of printing it (e.g. summary.txt)",
    )
    args = parser.parse_args()

    summary = format_summary(load_report(args.report))

    if args.output:
        args.output.write_text(summary + "\n")
    else:
        print(summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
