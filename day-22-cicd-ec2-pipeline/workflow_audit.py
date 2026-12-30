#!/usr/bin/env python3
"""Standard-library workflow audit for Day 22."""

import re
import sys
from pathlib import Path

USES_RE = re.compile(r"uses:\s*([^\s#]+)")
ALLOWED_ACTIONS = {"actions/checkout", "aws-actions/configure-aws-credentials"}


def audit_workflow(path: Path) -> tuple[bool, list[str]]:
    text = path.read_text(encoding="utf-8")
    issues: list[str] = []

    if re.search(r"^permissions:\s*\n\s+id-token:\s*write", text, re.MULTILINE):
        issues.append("id-token: write must be at job level, not top level")
    if "secrets." in text:
        issues.append("long-lived secrets.* disallowed")
    if "cancel-in-progress: true" in text and "lab22-deploy" in text:
        issues.append("deploy concurrency must use cancel-in-progress: false")
    if "environment:" not in text:
        issues.append("deploy job must declare an environment")

    for ref in USES_RE.findall(text):
        if "@" not in ref:
            issues.append(f"missing @ref in {ref}")
            continue
        act, pin = ref.split("@", 1)
        if act not in ALLOWED_ACTIONS:
            issues.append(f"action '{act}' not allowed")
        if not re.fullmatch(r"[0-9a-f]{40}", pin):
            issues.append(f"action '{act}' not 40-hex SHA pinned")

    return len(issues) == 0, issues


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    wf = day_dir.parent / ".github" / "workflows" / "lab22-pipeline.yml"
    ok, iss = audit_workflow(wf)
    print(f"Workflow lab22-pipeline.yml: {'PASS' if ok else 'FAIL'} {iss}")

    ap_dir = day_dir / "anti-patterns"
    for ap in sorted(ap_dir.glob("*.yml.txt")):
        ok_ap, iss_ap = audit_workflow(ap)
        if ok_ap:
            print(f"FAIL: anti-pattern {ap.name} was not rejected!")
            return 1
        print(f"  {ap.name}: REJECTED as expected ({', '.join(iss_ap)})")

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
