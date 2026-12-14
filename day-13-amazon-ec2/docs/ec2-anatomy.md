# EC2 Instance Anatomy

> Status: TO VERIFY against AWS EC2 documentation:
> https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/

## 1. EC2 Launch & Runtime Anatomy (Mermaid)

```mermaid
flowchart TB
    VPC["Default VPC & Public Subnet"] --> SG["Security Group: lab13-ssh<br/>Inbound TCP 22 from YOUR_IP/32 only"]
    SG --> EC2["EC2 Instance (Amazon Linux 2023)<br/>IMDSv2 Required | Shutdown: terminate"]
    AMI["Public SSM Parameter<br/>AL2023 AMI"] --> EC2
    KEY["Imported Public Key<br/>lab13-key (ed25519)"] --> EC2
    EBS["Encrypted EBS Root Volume<br/>DeleteOnTermination: true"] --> EC2
    PROF["Instance Profile: lab13-instance-profile<br/>Role: lab13-instance-role"] --> EC2
    EC2 -->|"IMDSv2 Token + Metadata"| PROF
```

## 2. EC2 Launch & Runtime Anatomy (ASCII Fallback)

```text
Default VPC / Public Subnet
  +-- Security Group (lab13-ssh): Inbound TCP 22 from <YOUR_IP>/32 ONLY
        |
        v
  EC2 Instance (AL2023 via public SSM parameter, --count 1)
    |-- SSH Key Pair: lab13-key (ed25519 public key imported; private key local in tmp/ssh)
    |-- Metadata: IMDSv2 required (HttpTokens=required, HttpEndpoint=enabled)
    |-- Root Volume: Encrypted EBS, DeleteOnTermination=true
    |-- Shutdown behavior: terminate
    '-- IAM Instance Profile (lab13-instance-profile -> lab13-instance-role)
          '-- Provides temporary STS credentials via IMDSv2 (no stored keys)
```
