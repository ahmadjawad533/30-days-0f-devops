# DNS Instructions (for `staging` and `production` modes)

> Status: TO VERIFY

1. When `run-web-lab.sh` prints the instance public IP to `/dev/tty`, create or update an `A` record at your DNS provider pointing `LAB17_DOMAIN` to that IP.
2. Wait for DNS propagation before pressing Enter to run `remote-tls.sh`.
3. Immediately after cleanup, **remove the DNS A record** so your domain does not point to a recycled AWS IP.
