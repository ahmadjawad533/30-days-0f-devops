#!/usr/bin/env bash
set -u

# Creates a local-only test branch with one failing unit test to observe CI failure on a PR.
# NEVER pushes. Author decides if/when to push.
BRANCH_NAME="lab20-failing-test-demo"
git switch -c "${BRANCH_NAME}" || exit 1
cat > day-19-cicd-explained/app/test_lab20_fail.py <<'PYEOF'
import unittest
class TestLab20Fail(unittest.TestCase):
    def test_intentional_ci_fail(self):
        self.fail("Intentional Day 20 CI failure demo")
PYEOF
echo "Created local branch ${BRANCH_NAME} with failing test. Do not merge; delete after testing."
