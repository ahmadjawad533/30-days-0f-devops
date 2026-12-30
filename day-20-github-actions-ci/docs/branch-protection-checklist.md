# Branch Protection Checklist (GitHub UI — Author Steps)

Reference: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches

- [ ] Open GitHub Repository -> **Settings** -> **Branches** (or **Rulesets**).
- [ ] Add protection rule for `main`.
- [ ] Enable **Require a pull request before merging**.
- [ ] Enable **Require status checks to pass before merging** and select `lint`, `test`, and `package`.
- [ ] Enable **Require branches to be up to date before merging**.
- [ ] Verify a failing PR (`make-failing-branch.sh`) is blocked from merging.
