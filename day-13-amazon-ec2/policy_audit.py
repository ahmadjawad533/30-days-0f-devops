#!/usr/bin/env python3
"""Standard-library audit for Day 13 IAM policies and EC2 anti-patterns."""

import json
import sys
from pathlib import Path


def _as_list(val):
    if val is None:
        return []
    return val if isinstance(val, list) else [val]


def audit_policy(path: Path) -> tuple[bool, list[str]]:
    msgs = []
    try:
        raw = path.read_text(encoding="utf-8")
        doc = json.loads(raw)
    except Exception as exc:
        return False, [f"Invalid JSON in {path.name}: {exc}"]

    if "AdministratorAccess" in raw:
        return False, [f"{path.name}: references AdministratorAccess"]

    stmts = _as_list(doc.get("Statement"))
    if not stmts:
        return False, [f"{path.name}: missing Statement"]

    ok = True
    for idx, s in enumerate(stmts, start=1):
        effect = s.get("Effect", "")
        actions = _as_list(s.get("Action"))
        if effect == "Allow":
            for act in actions:
                if act == "*" or act.endswith(":*") or act.startswith("iam:"):
                    msgs.append(f"  FAIL {path.name} stmt {idx}: broad Action '{act}'")
                    ok = False
    return ok, msgs


def audit_anti_pattern(path: Path) -> tuple[bool, str]:
    raw = path.read_text(encoding="utf-8")
    if path.suffix == ".txt" and path.name.endswith(".json.txt"):
        doc = json.loads(raw)
        if "IpPermissions" in doc:
            for perm in doc["IpPermissions"]:
                for r in perm.get("IpRanges", []):
                    if r.get("CidrIp") == "0.0.0.0/0":
                        return False, "open 0.0.0.0/0 SSH rule"
        if "MetadataOptions" in doc:
            if doc["MetadataOptions"].get("HttpTokens") != "required":
                return False, "IMDSv2 not required"
            return True, "IMDSv2 required"
    if "AWS_ACCESS_KEY_ID" in raw or "AWS_SECRET_ACCESS_KEY" in raw:
        return False, "hardcoded credentials in user-data"
    return True, "ok"


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    overall = True

    print("=== Auditing policies/ ===")
    for p in sorted((day_dir / "policies").glob("*.json.template")):
        ok, msgs = audit_policy(p)
        print(f"  {p.name}: {'PASS' if ok else 'FAIL'}")
        for m in msgs:
            print(m)
        if not ok:
            overall = False

    print("\n=== Self-testing against anti-patterns/ ===")
    for ap in sorted((day_dir / "anti-patterns").glob("*.txt")):
        ok, reason = audit_anti_pattern(ap)
        expected_pass = ap.name == "corrected-metadata.json.txt"
        if expected_pass and ok:
            print(f"  {ap.name}: PASS ({reason})")
        elif not expected_pass and not ok:
            print(f"  {ap.name}: REJECTED as expected ({reason})")
        else:
            print(f"  {ap.name}: SELF-TEST FAILED (ok={ok}, reason={reason})")
            overall = False

    return 0 if overall else 1


if __name__ == "__main__":
    sys.exit(main())
