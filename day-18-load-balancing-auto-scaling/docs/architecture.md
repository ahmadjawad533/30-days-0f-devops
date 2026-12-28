# Day 18 Architecture: ALB + Auto Scaling Group

> Status: TO VERIFY against AWS ELB and Auto Scaling documentation:
> https://docs.aws.amazon.com/elasticloadbalancing/latest/application/
> https://docs.aws.amazon.com/autoscaling/ec2/userguide/

## 1. Architecture Diagram (Mermaid)

```mermaid
flowchart TB
    Client["Client (/32 only)"] -->|"HTTP 80 / HTTPS 443"| ALB["Application Load Balancer<br/>(Public Subnets A & B)<br/>SG: lab18-alb-sg"]
    ALB -->|"HTTP 8080 (SG ref)"| TG["Target Group (/health)"]
    subgraph ASG["Auto Scaling Group (min 2, desired 2, max <= 3)"]
        AppA["Private Subnet A<br/>EC2 Instance (IMDSv2, no key)"]
        AppB["Private Subnet B<br/>EC2 Instance (IMDSv2, no key)"]
    end
    TG --> AppA
    TG --> AppB
```

## 2. Architecture Diagram (ASCII Fallback)

```text
Client (<YOUR_IP>/32 ONLY)
  --> ALB (Public Subnets A & B, SG: lab18-alb-sg)
        |-- Target Group (health check: /health)
        '-- ASG (min/desired 2, max <= 3, ELB health check)
              |-- Private Subnet A: EC2 (lab18-app-sg: 8080 from lab18-alb-sg only)
              '-- Private Subnet B: EC2 (lab18-app-sg: 8080 from lab18-alb-sg only)
```
