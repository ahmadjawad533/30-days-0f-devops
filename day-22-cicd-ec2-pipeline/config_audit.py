#!/usr/bin/env python3
"""Standard-library IAM policy & config audit for Day 22."""

import json
import sys
from pathlib import Path


def audit_policy(path: Path) -> tuple[bool, list[str]]:
    raw = path.read_text(encoding="utf-8").replace("@KEEP_COUNT@", "5")
    doc = json.loads(raw)
    issues: list[str] = []
    for stmt in doc.get("Statement", []):
        if stmt.get("Action") == "*" or stmt.get("Action") == "ssm:*":
            issues.append("wildcard ssm:* or * disallowed")
        if stmt.get("Action") == "ssm:SendCommand" and "instance/*" in str(stmt.get("Resource", "")):
            cond = stmt.get("Condition", {}).get("StringEquals", {})
            if cond.get("aws:ResourceTag/project") != "30days-lab22":
                issues.append("ssm:SendCommand on instances must require aws:ResourceTag/project=30days-lab22")
    return len(issues) == 0, issues


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    overall = True
    for p in sorted((day_dir / "policies").glob("*.json.template")):
        ok, iss = audit_policy(p)
        print(f"  {p.name}: {'PASS' if ok else 'FAIL'} {iss}")
        if not ok:
            overall = False

    for ap in sorted((day_dir / "anti-patterns").glob("*.json.txt")):
        ok_ap, iss_ap = audit_policy(ap)
        if ok_ap:
            print(f"  FAIL: anti-pattern {ap.name} not rejected!")
            overall = False
        else:
            print(f"  {ap.name}: REJECTED as expected ({', '.join(iss_ap)})")

    return 0 if overall else 1


if __name__ == "__main__":
    sys.exit(main())
