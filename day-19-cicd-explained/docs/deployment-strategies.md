# Deployment Strategies

| Strategy | Mechanism | Rollback Speed | Status |
| :--- | :--- | :--- | :--- |
| In-place overwrite | Overwrite files in a single directory | Slow (must re-deploy old version) | TO VERIFY |
| Atomic symlink switch | Extract to new dir, switch `current` symlink, restart & health check | Fast (switch symlink back) | TO VERIFY |
| Blue-Green | Two parallel environments behind a load balancer | Fast (flip listener/target) | TO VERIFY |
| Canary | Shift small percentage of traffic to new version first | Fast (route 0% to canary) | TO VERIFY |
