# Day 15 Security Groups vs. NACLs Experiments (E0–E5)

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E0 | SGs deny inbound by default | `curl` from client to server `:8080` before adding SG rule | Connection times out / blocked | `02-experiments.txt` | TO VERIFY |
| E1 | SG-to-SG reference allows traffic | Authorize TCP 8080 on `lab15-server-sg` from `lab15-client-sg` | `curl` returns `lab15-ok` | `02-experiments.txt` | TO VERIFY |
| E2 | SGs are stateful | Revoke `lab15-server-sg` outbound rule, `curl` `:8080`, then restore | `curl` still succeeds (return traffic tracked) | `02-experiments.txt` | TO VERIFY |
| E3 | NACLs are stateless | Delete `lab15-server-nacl` outbound ephemeral rule (`1024-65535`), `curl`, then recreate | `curl` fails without return rule, succeeds once restored | `02-experiments.txt` | TO VERIFY |
| E4 | NACL rules evaluate in ascending number order | Add rule 90 DENY (before rule 100 ALLOW) -> blocked; replace with rule 120 DENY -> allowed | Rule 90 blocks; rule 120 is bypassed by rule 100 | `02-experiments.txt` | TO VERIFY |
| E5 | Cleanup restores default NACL & deletes `lab15-` objects | Restore original NACL association, delete custom NACL, instances, SGs, VPC | `none remaining` | `03-cleanup-verify.txt` | TO VERIFY |
