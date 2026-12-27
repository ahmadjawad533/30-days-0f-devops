#!/usr/bin/env python3
"""Standard-library audit for Day 16 S3 policies and anti-patterns."""

import json
import sys
from pathlib import Path


def _as_list(val):
    if val is None:
        return []
    return val if isinstance(val, list) else [val]


def audit_policy(path: Path) -> tuple[bool, list[str]]:
    raw = path.read_text(encoding="utf-8")
    doc = json.loads(raw)
    if "Rules" in doc:
        return True, ["lifecycle config valid JSON"]

    stmts = _as_list(doc.get("Statement"))
    if not stmts:
        return False, ["missing Statement"]

    ok = True
    msgs = []
    for idx, s in enumerate(stmts, start=1):
        effect = s.get("Effect", "")
        actions = _as_list(s.get("Action"))
        resources = _as_list(s.get("Resource"))
        if effect == "Allow":
            for act in actions:
                if act == "*" or act.endswith(":*"):
                    msgs.append(f"stmt {idx}: wildcard Allow action '{act}'")
                    ok = False
            if "*" in resources:
                msgs.append(f"stmt {idx}: Allow Resource '*' disallowed")
                ok = False
            if s.get("Principal") == "*":
                msgs.append(f"stmt {idx}: Allow Principal '*' disallowed")
                ok = False
    return ok, msgs


def audit_anti_pattern(path: Path) -> tuple[bool, str]:
    raw = path.read_text(encoding="utf-8")
    if path.name.endswith(".json.txt"):
        doc = json.loads(raw)
        if doc.get("ACL") == "public-read":
            return False, "public-read ACL"
        if "PublicAccessBlockConfiguration" in doc:
            cfg = doc["PublicAccessBlockConfiguration"]
            if not all(cfg.values()):
                return False, "Block Public Access disabled"
        if "Statement" in doc:
            return audit_policy(path)[0], "policy check"
    if "EXAMPLE_SECRET" in raw or "token=" in raw:
        return False, "secret embedded in object key"
    return True, "ok"


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    overall = True

    print("=== Auditing policies/ ===")
    for p in sorted((day_dir / "policies").glob("*.json.template")):
        ok, msgs = audit_policy(p)
        print(f"  {p.name}: {'PASS' if ok else 'FAIL'} {msgs}")
        if not ok:
            overall = False

    print("\n=== Self-testing against anti-patterns/ ===")
    for ap in sorted((day_dir / "anti-patterns").glob("*.txt")):
        ok, reason = audit_anti_pattern(ap)
        expected_pass = ap.name == "corrected-bucket-policy.json.txt"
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
