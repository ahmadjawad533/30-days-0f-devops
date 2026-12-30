# SHA Pinning Notes

Reference: https://docs.github.com/en/actions/security-for-github-actions/security-guides/security-hardening-for-github-actions

| Action | Why Pin to 40-Hex Commit SHA? | Comment Convention | Status |
| :--- | :--- | :--- | :--- |
| `actions/checkout` | Mutable tags (`@v4`) can be moved upstream; a 40-hex SHA is immutable | `uses: actions/checkout@<40-hex-sha> # vX.Y.Z` | TO VERIFY |
| `actions/setup-python` | Ensures exact verified action code runs in CI | `uses: actions/setup-python@<40-hex-sha> # vX.Y.Z` | TO VERIFY |
| `actions/upload-artifact` | Prevents supply-chain tampering of artifact upload step | `uses: actions/upload-artifact@<40-hex-sha> # vX.Y.Z` | TO VERIFY |
