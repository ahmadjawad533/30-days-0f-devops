#!/usr/bin/env python3
"""Standard-library IAM policy audit and anti-pattern self-test for Day 12."""

import json
import sys
from pathlib import Path


def _as_list(value):
    if value is None:
        return []
    if isinstance(value, list):
        return value
    return [value]


def audit_policy_doc(path: Path) -> tuple[bool, list[str]]:
    """Audit a single IAM policy JSON document. Returns (passed, messages)."""
    messages = []
    try:
        raw = path.read_text(encoding="utf-8")
        doc = json.loads(raw)
    except Exception as exc:
        return False, [f"Invalid JSON in {path.name}: {exc}"]

    if "AdministratorAccess" in raw:
        return False, [f"{path.name}: references AdministratorAccess"]

    statements = _as_list(doc.get("Statement"))
    if not statements:
        return False, [f"{path.name}: missing Statement list"]

    passed = True
    for idx, stmt in enumerate(statements, start=1):
        effect = stmt.get("Effect", "")
        actions = _as_list(stmt.get("Action"))
        not_actions = _as_list(stmt.get("NotAction"))
        resources = _as_list(stmt.get("Resource"))
        not_resources = _as_list(stmt.get("NotResource"))
        principal = stmt.get("Principal")
        has_cond = "Condition" in stmt

        messages.append(
            f"  Statement {idx}: Effect={effect}, Action={actions or not_actions}, "
            f"Resource={resources or not_resources}, Condition={has_cond}"
        )

        if "NotPrincipal" in stmt:
            messages.append(f"  FAIL {path.name} stmt {idx}: NotPrincipal is disallowed")
            passed = False

        if effect == "Allow":
            if not_actions:
                messages.append(f"  FAIL {path.name} stmt {idx}: NotAction in Allow is disallowed")
                passed = False
            if not_resources:
                messages.append(f"  FAIL {path.name} stmt {idx}: NotResource in Allow is disallowed")
                passed = False
            for act in actions:
                if act == "*" or act.endswith(":*") or act.startswith("iam:"):
                    messages.append(f"  FAIL {path.name} stmt {idx}: overly broad Action '{act}'")
                    passed = False
            if principal == "*" or (isinstance(principal, dict) and "*" in _as_list(principal.get("AWS"))):
                messages.append(f"  FAIL {path.name} stmt {idx}: Principal '*' in Allow is disallowed")
                passed = False

    if path.name == "trust-policy.json.template":
        if len(statements) != 1:
            messages.append("  FAIL trust-policy: must have exactly 1 statement")
            passed = False
        else:
            s = statements[0]
            p_aws = s.get("Principal", {}).get("AWS") if isinstance(s.get("Principal"), dict) else None
            if s.get("Action") != "sts:AssumeRole" or p_aws != "arn:aws:iam::@ACCOUNT_ID@:root":
                messages.append("  FAIL trust-policy: must allow sts:AssumeRole for arn:aws:iam::@ACCOUNT_ID@:root")
                passed = False

    if path.name == "region-lock-deny.json.template":
        cond = statements[0].get("Condition", {}) if statements else {}
        reg_val = cond.get("StringNotEquals", {}).get("aws:RequestedRegion")
        if reg_val != "@LAB_REGION@":
            messages.append("  FAIL region-lock-deny: must condition on aws:RequestedRegion == @LAB_REGION@")
            passed = False

    return passed, messages


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    policy_dir = day_dir / "policies"
    anti_dir = day_dir / "anti-patterns"

    overall_ok = True

    print("=== Auditing policies/ ===")
    for p in sorted(policy_dir.glob("*.json.template")):
        print(f"Checking {p.name}:")
        ok, msgs = audit_policy_doc(p)
        for m in msgs:
            print(m)
        print(f"  Result: {'PASS' if ok else 'FAIL'}")
        if not ok:
            overall_ok = False

    print("\n=== Self-testing against anti-patterns/ ===")
    for ap in sorted(anti_dir.glob("*.json.txt")):
        ok, msgs = audit_policy_doc(ap)
        expected_pass = ap.name == "corrected-policy.json.txt"
        if expected_pass and ok:
            print(f"  {ap.name}: PASS (expected PASS)")
        elif not expected_pass and not ok:
            print(f"  {ap.name}: REJECTED as expected")
        else:
            print(f"  {ap.name}: SELF-TEST FAILED (ok={ok}, expected_pass={expected_pass})")
            for m in msgs:
                print(m)
            overall_ok = False

    return 0 if overall_ok else 1


if __name__ == "__main__":
    sys.exit(main())
