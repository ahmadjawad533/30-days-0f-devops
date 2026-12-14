# VPC Architecture Anatomy

> Status: TO VERIFY against AWS VPC documentation:
> https://docs.aws.amazon.com/vpc/latest/userguide/

## 1. Two-AZ Public & Private VPC (Mermaid)

```mermaid
flowchart TB
    Internet["Internet"] <--> IGW["Internet Gateway (lab14-igw)"]
    subgraph VPC["VPC (lab14-vpc, RFC 1918 CIDR)"]
        subgraph AZA["Availability Zone A"]
            PubA["Public Subnet A (lab14-public-a)<br/>Route: 0.0.0.0/0 -> IGW"]
            PrivA["Private Subnet A (lab14-private-a)<br/>Route: local only (or NAT in T3)"]
            NAT["Optional T3: EIP + NAT Gateway"]
            PubA --- NAT
        end
        subgraph AZB["Availability Zone B"]
            PubB["Public Subnet B (lab14-public-b)<br/>Route: 0.0.0.0/0 -> IGW"]
            PrivB["Private Subnet B (lab14-private-b)<br/>Route: local only (or NAT in T3)"]
        end
    end
    IGW <--> PubA
    IGW <--> PubB
```

## 2. Two-AZ Public & Private VPC (ASCII Fallback)

```text
Internet <---> Internet Gateway (lab14-igw)
                 |
   +-------------+-------------+  VPC (lab14-vpc)
   |                           |
[AZ-A]                      [AZ-B]
  Public-A (/24)              Public-B (/24)
   - Route: 0.0.0.0/0 -> IGW   - Route: 0.0.0.0/0 -> IGW
   - T2: public-ec2            - T3: (NAT lives in Public-A)
  Private-A (/24)             Private-B (/24)
   - Route: local (T1/T2)      - Route: local (T1/T2)
   - Route: 0.0.0.0/0 -> NAT (T3 only)
   - T2: private-ec2 (no public IP)
```
