# IAM Policy Evaluation & AssumeRole Flow

> Status: TO VERIFY against AWS policy evaluation documentation:
> https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html

## 1. Policy Evaluation Flow (Mermaid)

```mermaid
flowchart TD
    Req["Incoming Request<br/>(Principal, Action, Resource, Context)"] --> ExpDeny{"Explicit Deny in any<br/>applicable policy?"}
    ExpDeny -- Yes --> Deny1["DENY (Explicit Deny)"]
    ExpDeny -- No --> OrgLimit{"Allowed by SCPs / RCPs<br/>(if Organizations used)?"}
    OrgLimit -- No --> Deny2["DENY (Implicit Deny)"]
    OrgLimit -- Yes --> ResPol{"Allowed by Resource-Based<br/>Policy?"}
    ResPol -- "Yes (same account)" --> Allow1["ALLOW"]
    ResPol -- "No / Cross-account" --> IdPol{"Allowed by Identity-Based<br/>Policy?"}
    IdPol -- No --> Deny3["DENY (Implicit Deny)"]
    IdPol -- Yes --> Bound{"Allowed by Permissions<br/>Boundary (if attached)?"}
    Bound -- No --> Deny4["DENY (Implicit Deny)"]
    Bound -- Yes --> Sess{"Allowed by Session<br/>Policy (if present)?"}
    Sess -- No --> Deny5["DENY (Implicit Deny)"]
    Sess -- Yes --> Allow2["ALLOW"]
```

## 2. Policy Evaluation Flow (ASCII Fallback)

```text
Incoming Request (Principal, Action, Resource, Context)
  |
  +--> [1] Any Explicit Deny in any applicable policy?
  |      |-- YES --> DENY (Explicit Deny)
  |      '-- NO  --> continue
  |
  +--> [2] Limiting layers (if present): SCPs / RCPs
  |      |-- Not allowed --> DENY (Implicit Deny)
  |      '-- Allowed / N/A --> continue
  |
  +--> [3] Allow check: Resource-based policy & Identity-based policy
  |      (Cross-account requests generally require Allow in both)
  |      |-- No Allow --> DENY (Implicit Deny)
  |      '-- Allowed --> continue
  |
  +--> [4] Limiting layers (if present): Permissions Boundary & Session Policy
         |-- Not allowed --> DENY (Implicit Deny)
         '-- Allowed / N/A --> ALLOW
```

## 3. STS AssumeRole Flow (Mermaid)

> Status: TO VERIFY against AWS STS & IAM Roles documentation:
> https://docs.aws.amazon.com/STS/latest/APIReference/
> https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles.html

```mermaid
sequenceDiagram
    participant Caller as Caller Principal
    participant STS as AWS STS
    participant Role as Target IAM Role
    participant Svc as AWS Service (e.g., EC2)

    Caller->>STS: sts:AssumeRole (RoleArn, RoleSessionName, DurationSeconds)
    STS->>Caller: Check caller identity policy allows sts:AssumeRole on RoleArn
    STS->>Role: Check Role Trust Policy allows Caller Principal
    STS-->>Caller: Temporary Credentials (AccessKeyId, SecretAccessKey, SessionToken, Expiration)
    Caller->>Svc: API Call signed with Temporary Credentials
    Svc->>Role: Evaluate Role Permission Policies (+ any explicit deny / boundaries)
    Svc-->>Caller: Response or AccessDenied
```

## 4. STS AssumeRole Flow (ASCII Fallback)

```text
Caller Principal
  |--(1) Call sts:AssumeRole (RoleArn, RoleSessionName, DurationSeconds) --> AWS STS
  |        |-- Checks Caller identity policy allows sts:AssumeRole
  |        '-- Checks Role trust policy allows Caller Principal
  |<-(2) Returns temporary credentials (AccessKeyId, SecretAccessKey, SessionToken, Expiration)
  |
  |--(3) Call AWS Service (e.g. EC2) using temporary credentials
           '-- Service evaluates Role permission policies (and any explicit deny)
```
