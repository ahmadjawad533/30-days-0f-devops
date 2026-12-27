# S3 Access Control & Security Layers

> Status: TO VERIFY against AWS S3 documentation:
> https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html

## 1. Security Layers Diagram (Mermaid)

```mermaid
flowchart TD
    Req["S3 Request"] --> BPA["1. Block Public Access<br/>(All 4 flags TRUE)"]
    BPA --> Own["2. Object Ownership<br/>(BucketOwnerEnforced: ACLs disabled)"]
    Own --> Pol["3. Bucket Policy<br/>(Deny HTTP via aws:SecureTransport=false<br/>+ Explicit Deny on specific key)"]
    Pol --> IAM["4. IAM Identity Policy<br/>(lab16-prefix-reader: s3:prefix logs/*)"]
    IAM --> Data["Private Versioned Bucket<br/>(SSE-S3 + Lifecycle)"]
```

## 2. Security Layers Diagram (ASCII Fallback)

```text
Incoming S3 Request
  --> [1] Block Public Access (all 4 flags TRUE)
  --> [2] BucketOwnerEnforced (ACLs disabled)
  --> [3] Bucket Policy (Deny non-TLS + Explicit Deny on single key)
  --> [4] IAM Identity Policy (e.g., s3:prefix == logs/*)
  --> Private Versioned S3 Bucket
```
