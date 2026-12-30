#!/usr/bin/env python3
"""Standard-library text-based GitHub Actions workflow security audit for Day 20."""

import re
import sys
from pathlib import Path

SHA_RE = re.compile(r"^\s*-?\s*(?:name:.*\n\s*)?uses:\s*([a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+)@([0-9a-f]{40})\b")
USES_RE = re.compile(r"uses:\s*([^\s#]+)")
EVENT_INTERP_RE = re.compile(r"\$\{\{\s*github\.event\.[^}]+\}\}")


def audit_workflow(path: Path) -> tuple[bool, list[str]]:
    text = path.read_text(encoding="utf-8")
    issues: list[str] = []

    for forbidden in [
        "pull_request_target",
        "workflow_run",
        "self-hosted",
        "write-all",
        "continue-on-error: true",
        "ACTIONS_STEP_DEBUG",
        "ACTIONS_RUNNER_DEBUG",
        "curl | bash",
        "secrets.",
    ]:
        if forbidden in text:
            issues.append(f"forbidden pattern '{forbidden}'")

    if "permissions:" not in text or "contents: read" not in text:
        issues.append("missing least-privilege 'contents: read' permissions")

    if "actions/checkout" in text and "persist-credentials: false" not in text:
        issues.append("actions/checkout missing 'persist-credentials: false'")

    uses_matches = USES_RE.findall(text)
    if not uses_matches:
        issues.append("no 'uses:' steps found")
    for ref in uses_matches:
        if "@" not in ref:
            issues.append(f"uses '{ref}' missing @ref")
            continue
        action, pin = ref.split("@", 1)
        if not action.startswith("actions/"):
            issues.append(f"non-actions/* action '{action}' disallowed")
        if not re.fullmatch(r"[0-9a-f]{40}", pin):
            issues.append(f"action '{action}' not pinned to 40-hex SHA (got '{pin}')")

    # Check for ${{ github.event.* }} inside run: blocks
    in_run = False
    for line in text.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("run:") or stripped.startswith("- run:"):
            in_run = True
            if EVENT_INTERP_RE.search(line):
                issues.append("event data interpolated inside run:")
            continue
        if in_run and (stripped.startswith("- ") or re.match(r"^[a-zA-Z_-]+:", stripped)):
            in_run = False
        if in_run and EVENT_INTERP_RE.search(line):
            issues.append("event data interpolated inside multiline run:")

    if "@" in text:
        for m in re.findall(r"@[A-Z0-9_]+@", text):
            issues.append(f"unresolved placeholder '{m}'")

    return len(issues) == 0, issues


def main() -> int:
    day_dir = Path(__file__).resolve().parent
    repo_root = day_dir.parent
    wf = repo_root / ".github" / "workflows" / "lab20-ci.yml"

    overall = True
    print("=== Auditing .github/workflows/lab20-ci.yml ===")
    ok, issues = audit_workflow(wf)
    print(f"  lab20-ci.yml: {'PASS' if ok else 'FAIL'}")
    for i in issues:
        print(f"    - {i}")
    if not ok:
        overall = False

    print("\n=== Self-testing against anti-patterns/ ===")
    for ap in sorted((day_dir / "anti-patterns").glob("*.yml.txt")):
        ok_ap, iss_ap = audit_workflow(ap)
        expected_pass = ap.name == "corrected-workflow.yml.txt"
        if expected_pass and ok_ap:
            print(f"  {ap.name}: PASS (expected PASS)")
        elif not expected_pass and not ok_ap:
            print(f"  {ap.name}: REJECTED as expected ({', '.join(iss_ap)})")
        else:
            print(f"  {ap.name}: SELF-TEST FAILED (ok={ok_ap}, issues={iss_ap})")
            overall = False

    return 0 if overall else 1


if __name__ == "__main__":
    sys.exit(main())
