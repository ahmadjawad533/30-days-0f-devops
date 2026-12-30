#!/usr/bin/env python3
"""Standard-library Terraform config audit for Day 23 + anti-pattern self-test."""

import re
import sys
from pathlib import Path

FORBIDDEN_PATTERNS = [
    ("provisioner", r'\bprovisioner\s+"'),
    ("null_resource", r'\bresource\s+"null_resource"'),
    ("external_or_http_data", r'\bdata\s+"(external|http)"'),
    ("provider_credentials", r'\b(access_key|secret_key|profile|assume_role)\s*='),
    ("exposed_arn_or_account", r'output\s+"[^"]*(arn|account)[^"]*"'),
    ("hardcoded_12_digits", r'\b[0-9]{12}\b'),
]


def audit_tf_text(text: str) -> list[str]:
    issues = []
    for name, pat in FORBIDDEN_PATTERNS:
        if re.search(pat, text):
            issues.append(name)
    return issues


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    overall = True

    for sub in ["local-lab", "aws-lab"]:
        tf_text = "\n".join(p.read_text(encoding="utf-8") for p in sorted((day_dir / sub).glob("*.tf")))
        iss = audit_tf_text(tf_text)
        if sub == "aws-lab" and 'project = "30days-lab23"' not in tf_text:
            iss.append("missing default_tags project=30days-lab23")
        print(f"  {sub}: {'PASS' if not iss else 'FAIL'} {iss}")
        if iss:
            overall = False

    print("\n=== Self-testing anti-patterns/ ===")
    for ap in sorted((day_dir / "anti-patterns").glob("*.tf.txt")):
        iss = audit_tf_text(ap.read_text(encoding="utf-8"))
        expected_pass = ap.name == "corrected-provider.tf.txt"
        if expected_pass and not iss:
            print(f"  {ap.name}: PASS (expected PASS)")
        elif not expected_pass and iss:
            print(f"  {ap.name}: REJECTED as expected ({', '.join(iss)})")
        else:
            print(f"  {ap.name}: SELF-TEST FAILED (iss={iss})")
            overall = False

    return 0 if overall else 1


if __name__ == "__main__":
    sys.exit(main())
