# Day 17 Architecture: Nginx Reverse Proxy + Gunicorn + TLS

> Status: TO VERIFY against AWS EC2, Nginx, and Mozilla SSL docs:
> https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/
> https://nginx.org/en/docs/
> https://ssl-config.mozilla.org/

## 1. Architecture Diagram (Mermaid)

```mermaid
flowchart LR
    Client["Browser / curl"] -->|"TCP 80/443 (0.0.0.0/0)"| SG["SG: lab17-web-sg<br/>(TCP 22 from /32; 80/443 world)"]
    SG --> Nginx["Nginx (:80 ACME webroot / :443 TLS)"]
    Nginx -->|"proxy_pass 127.0.0.1:8000"| Gunicorn["Gunicorn (user: lab17app)<br/>Flask /health, /version"]
```

## 2. Architecture Diagram (ASCII Fallback)

```text
Internet (TCP 80/443) + Admin (TCP 22 from /32)
  --> Security Group: lab17-web-sg
        --> EC2 Instance (AL2023, IMDSv2, no IAM role)
              |-- Nginx (:80 ACME /.well-known/acme-challenge/, :443 TLSv1.2/1.3)
              '-- proxy_pass http://127.0.0.1:8000
                    '-- Gunicorn (nologin user lab17app, systemd hardened)
                          '-- Flask app (/health, /version)
```
