#!/usr/bin/env python3
"""Standard-library workflow & OIDC/ECR policy audit for Day 21."""

import json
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
        issues.append("long-lived secrets.* must not be used (use OIDC + vars.AWS_ROLE_ARN)")

    for ref in USES_RE.findall(text):
        if "@" not in ref:
            issues.append(f"uses '{ref}' missing @ref")
            continue
        action, pin = ref.split("@", 1)
        if action not in ALLOWED_ACTIONS:
            issues.append(f"action '{action}' not in allowlist {sorted(ALLOWED_ACTIONS)}")
        if not re.fullmatch(r"[0-9a-f]{40}", pin):
            issues.append(f"action '{action}' not 40-hex SHA pinned")

    return len(issues) == 0, issues


def audit_policy_json(path: Path) -> tuple[bool, list[str]]:
    text = path.read_text(encoding="utf-8")
    doc = json.loads(text)
    issues: list[str] = []

    for stmt in doc.get("Statement", []):
        cond = stmt.get("Condition", {})
        for op, kv in cond.items():
            sub = kv.get("token.actions.githubusercontent.com:sub", "")
            if "*" in str(sub) or "StringLike" in op:
                issues.append("wildcard or StringLike in OIDC sub condition disallowed")
        if stmt.get("Action") == "ecr:*" or stmt.get("Resource") == "*" and stmt.get("Action") != "ecr:GetAuthorizationToken":
            issues.append("overly broad ECR push permission")

    if doc.get("imageTagMutability") == "MUTABLE":
        issues.append("MUTABLE ECR tag mutability disallowed")

    return len(issues) == 0, issues


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    wf = day_dir.parent / ".github" / "workflows" / "lab21-ecr.yml"
    overall = True

    ok, iss = audit_workflow(wf)
    print(f"Workflow lab21-ecr.yml: {'PASS' if ok else 'FAIL'} {iss}")
    if not ok:
        overall = False

    print("\n=== Self-testing anti-patterns/ ===")
    for ap in sorted((day_dir / "anti-patterns").glob("*.txt")):
        if ap.name.endswith(".yml.txt"):
            ok_ap, iss_ap = audit_workflow(ap)
        elif ap.name.endswith(".json.txt"):
            ok_ap, iss_ap = audit_policy_json(ap)
        else:
            continue
        expected_pass = ap.name == "corrected-oidc-trust.json.txt"
        if expected_pass and ok_ap:
            print(f"  {ap.name}: PASS (expected PASS)")
        elif not expected_pass and not ok_ap:
            print(f"  {ap.name}: REJECTED as expected ({', '.join(iss_ap)})")
        else:
            print(f"  {ap.name}: SELF-TEST FAILED (ok={ok_ap}, {iss_ap})")
            overall = False

    return 0 if overall else 1


if __name__ == "__main__":
    sys.exit(main())
