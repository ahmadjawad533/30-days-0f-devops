# Packet Path: Security Groups vs. Network ACLs

> Status: TO VERIFY against AWS VPC documentation:
> https://docs.aws.amazon.com/vpc/latest/userguide/security-groups.html
> https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html

## 1. Packet Evaluation Path (Mermaid)

```mermaid
flowchart LR
    Client["lab15-client (Public Subnet)<br/>lab15-client-sg"] -->|"1. Request TCP :8080"| ClientSG["Client SG Outbound<br/>(Stateful)"]
    ClientSG -->|"2. Leaves Public Subnet"| ServerNACLIn["lab15-server-nacl Inbound<br/>(Stateless, Rule # order)"]
    ServerNACLIn -->|"3. Enters Private Subnet"| ServerSGIn["lab15-server-sg Inbound<br/>(Stateful, Allow from client SG)"]
    ServerSGIn --> Server["lab15-server :8080"]
    Server -->|"4. Return Packet (ephemeral port)"| ServerSGOut["lab15-server-sg Outbound<br/>(Stateful: return allowed even if egress revoked)"]
    ServerSGOut --> ServerNACLOut["lab15-server-nacl Outbound<br/>(Stateless: MUST allow 1024-65535)"]
    ServerNACLOut --> Client
```

## 2. Packet Evaluation Path (ASCII Fallback)

```text
lab15-client (Public Subnet)
  |--[Request: client:ephemeral -> server:8080]-->
  |   [lab15-client-sg Outbound] (stateful)
  |   [lab15-server-nacl Inbound] (stateless, lowest rule number wins)
  |   [lab15-server-sg Inbound] (stateful, allows TCP 8080 from lab15-client-sg)
  v
lab15-server (:8080 in Private Subnet)
  |
  |--[Return: server:8080 -> client:ephemeral]-->
  |   [lab15-server-sg Outbound] (stateful: return traffic allowed even if egress rule removed)
  |   [lab15-server-nacl Outbound] (stateless: MUST explicitly allow ephemeral ports 1024-65535)
  v
lab15-client
```
