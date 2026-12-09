# Multi-Region AWS VPC Peering with Zero-Trust Access (Terraform)

This project provisions a bidirectional, cross-region **AWS VPC Peering** connection between **us-east-1 (Primary)** and **us-west-2 (Secondary)** using Terraform, implementing **Zero-Trust Security** and **Least-Privilege Networking** while remaining **Free-Tier friendly** by avoiding NAT Gateways.

---

## Architecture Diagram

```text
+---------------------------------------------------------------------------------------------------+

|                                         AWS CLOUD (GLOBAL)                                        |
|                                                                                                   |
|   +-------------------------------------------+   +-------------------------------------------+   |
|   |        PRIMARY REGION (us-east-1)         |   |       SECONDARY REGION (us-west-2)        |   |
|   |                                           |   |                                           |   |
|   |  +-------------------------------------+  |   |  +-------------------------------------+  |   |
|   |  |          VPC A (10.0.0.0/16)        |  |   |  |          VPC B (10.1.0.0/16)        |  |   |
|   |  |                                     |  |   |  |                                     |  |   |
|   |  |  +-------------------------------+  |  |   |  |  +-------------------------------+  |  |   |
|   |  |  |   Public Subnet (10.0.1.0/24) |  |  |   |  |  |   Public Subnet (10.1.1.0/24) |  |  |   |
|   |  |  |                               |  |  |   |  |  |                               |  |  |   |
|   |  |  |  +-------------------------+  |  |  |   |  |  |  +-------------------------+  |  |  |   |
|   |  |  |  |      EC2 Instance A     |  |  |  |   |  |  |  |      EC2 Instance B     |  |  |  |   |
|   |  |  |  |     (Amazon Linux 2023) |  |  |  |   |  |  |  |     (Amazon Linux 2023) |  |  |  |   |
|   |  |  |  |       Nginx (Port 80)   |  |  |  |   |  |  |  |       Nginx (Port 80)   |  |  |  |   |
|   |  |  |  +------------+------------+  |  |  |   |  |  |  +------------+------------+  |  |  |   |
|   |  |  |               |               |  |  |   |  |  |               |               |  |  |   |
|   |  |  |        [Security Group]       |  |  |   |  |  |        [Security Group]       |  |  |   |
|   |  |  |   IN:  TCP/80 & ICMP from     |  |  |   |  |  |   IN:  TCP/80 & ICMP from     |  |  |   |
|   |  |  |        10.1.0.0/16 ONLY       |  |  |   |  |  |        10.0.0.0/16 ONLY       |  |  |   |
|   |  |  |   OUT: 0.0.0.0/0 (All)        |  |  |   |  |  |   OUT: 0.0.0.0/0 (All)        |  |  |   |
|   |  |  +---------------+---------------+  |  |   |  |  +---------------+---------------+  |  |   |
|   |  |                  |                  |  |   |  |                  |                  |  |   |
|   |  |         [Route Table A]             |  |   |  |         [Route Table B]             |  |   |
|   |  |   • 10.0.0.0/16 -> Local            |  |   |  |   • 10.1.0.0/16 -> Local            |  |   |
|   |  |   • 10.1.0.0/16 -> Peering (pcx)    |  |   |  |   • 10.0.0.0/16 -> Peering (pcx)    |  |   |
|   |  |   • 0.0.0.0/0   -> IGW A            |  |   |  |   • 0.0.0.0/0   -> IGW B            |  |   |
|   |  +--------+------------------+---------+  |   |  +---------+------------------+--------+  |   |
|   |           |                  |            |   |            |                  |           |   |
|   |     [Internet GW A]          +------------+---+------------+            [Internet GW B]   |   |
|   |           |                         AWS Private Backbone                      |           |   |
|   +-----------|----------------- (Cross-Region VPC Peering) ----------------------|-----------+   |
|               |                                                                   |               |
|               v                                                                   v               |
|     Outbound Internet ONLY                                              Outbound Internet ONLY    |
|   (Nginx install & SSM Agent)                                         (Nginx install & SSM Agent) |
+---------------------------------------------------------------------------------------------------+
                 ^
                 | HTTPS (No open inbound ports)
                 |
      [AWS Systems Manager (SSM)]
     IAM Role: AmazonSSMManagedInstanceCore
```

---

```mermaid
flowchart TB
    %% Global Services & Operator
    Operator(["👤 Admin / Operator<br/>(AWS Console or CLI)"])
    SSM["🔐 AWS Systems Manager (SSM)<br/>IAM Role: AmazonSSMManagedInstanceCore<br/>(Keyless HTTPS Session — Port 22 Closed)"]
    Internet(("🌐 Public Internet<br/>(Outbound ONLY for dnf & SSM)"))

    Operator -- "Start Session (HTTPS)" --> SSM

    %% Primary Region
    subgraph PrimaryRegion ["Primary Region: us-east-1"]
        subgraph VPCA ["VPC A: 10.0.0.0/16"]
            IGWA["Internet Gateway A"]
            subgraph SubnetA ["Public Subnet A: 10.0.1.0/24"]
                EC2A["🖥️ EC2 Instance A (AL2023)<br/>Nginx (TCP/80)<br/>Private IP: 10.0.1.x"]
                SGA["🛡️ Security Group A<br/>IN: TCP/80 & ICMP from 10.1.0.0/16 ONLY<br/>IN: 0.0.0.0/0 BLOCKED<br/>OUT: 0.0.0.0/0 Allowed"]
                RTA["🧭 Route Table A<br/>• 10.0.0.0/16 → Local<br/>• 10.1.0.0/16 → Peering (pcx)<br/>• 0.0.0.0/0 → IGW A"]
            end
        end
    end

    %% Secondary Region
    subgraph SecondaryRegion ["Secondary Region: us-west-2"]
        subgraph VPCB ["VPC B: 10.1.0.0/16"]
            IGWB["Internet Gateway B"]
            subgraph SubnetB ["Public Subnet B: 10.1.1.0/24"]
                EC2B["🖥️ EC2 Instance B (AL2023)<br/>Nginx (TCP/80)<br/>Private IP: 10.1.1.x"]
                SGB["🛡️ Security Group B<br/>IN: TCP/80 & ICMP from 10.0.0.0/16 ONLY<br/>IN: 0.0.0.0/0 BLOCKED<br/>OUT: 0.0.0.0/0 Allowed"]
                RTB["🧭 Route Table B<br/>• 10.1.0.0/16 → Local<br/>• 10.0.0.0/16 → Peering (pcx)<br/>• 0.0.0.0/0 → IGW B"]
            end
        end
    end

    %% Peering Connection
    Peering{{"🔗 Cross-Region VPC Peering (pcx)<br/>AWS Private Backbone (Bidirectional)"}}

    %% Connections - Primary
    EC2A --- SGA
    SGA --- RTA
    RTA -- "0.0.0.0/0 (Outbound)" --> IGWA
    IGWA --> Internet

    %% Connections - Secondary
    EC2B --- SGB
    SGB --- RTB
    RTB -- "0.0.0.0/0 (Outbound)" --> IGWB
    IGWB --> Internet

    %% Peering Traffic Flow
    RTA <-- "10.1.0.0/16 ↔ 10.0.0.0/16<br/>(HTTP / ICMP)" --> Peering
    Peering <-- "10.0.0.0/16 ↔ 10.1.0.0/16<br/>(HTTP / ICMP)" --> RTB

    %% SSM Agent Outbound Polling
    SSM -. "Outbound HTTPS via IGW" .- IGWA
    SSM -. "Outbound HTTPS via IGW" .- IGWB

    %% Styling
    classDef vpc fill:#f0f7ff,stroke:#0066cc,stroke-width:2px;
    classDef subnet fill:#ffffff,stroke:#3399ff,stroke-dasharray: 5 5;
    classDef sg fill:#fff5f5,stroke:#cc0000,stroke-width:1.5px;
    classDef peering fill:#f3e8ff,stroke:#7e22ce,stroke-width:2px;
    classDef ssm fill:#ecfdf5,stroke:#059669,stroke-width:2px;

    class VPCA,VPCB vpc;
    class SubnetA,SubnetB subnet;
    class SGA,SGB sg;
    class Peering peering;
    class SSM ssm;
```

---

## Security & Architectural Highlights

1. **Zero Open Inbound Internet Ports (`0.0.0.0/0` Blocked):** Security groups block all inbound public traffic, relying on stateful default-deny rules while using Internet Gateways strictly for outbound package installation and SSM registration.
2. **Keyless Access via AWS Systems Manager (SSM):** Replaces static SSH keys and Port 22 exposure with the `AmazonSSMManagedInstanceCore` IAM role via an Instance Profile.
3. **Least-Privilege Cross-VPC Firewall Rules:** Inbound security group rules are restricted strictly to **TCP Port 80 (HTTP)** and **ICMP (Ping)** scoped to peer CIDR blocks (`10.0.0.0/16` ↔ `10.1.0.0/16`).
4. **Decoupled Route & State Management:** Uses standalone `aws_route` resources alongside an encrypted S3 backend with native locking (`use_lockfile = true`).

---

## Project Structure

* `backend.tf`: Remote S3 state storage with native `.tflock` locking.
* `versions.tf` & `provider.tf`: Terraform CLI, AWS provider constraints, and aliased regional providers (`aws.primary`, `aws.secondary`).
* `variables.tf`, `locals.tf`, & `data.tf`: Configuration variables, dynamic CIDR math, tagging, and Amazon Linux 2023 AMI lookups.
* `vpc.tf`, `peering.tf`, & `security.tf`: VPCs, public subnets, Internet Gateways, cross-region peering configuration, IAM roles, and security groups.
* `compute.tf` & `outputs.tf`: EC2 bootstrap scripts (Nginx) and connection/verification output commands.

---

## Prerequisites & Deployment

* **Prerequisites:** Terraform `>= 1.6.0`, configured AWS CLI/SSO, an existing S3 state bucket in `us-east-1`, and appropriate IAM permissions.
* **Deployment:**
  ```bash
  aws sso login
  terraform init
  terraform validate
  terraform apply -auto-approve
  ```
* **Verification:** Connect to EC2 instances via AWS SSM Session Manager and test cross-region connectivity (`ping` and `curl` over private IPs).
* **Cleanup:** Run `terraform destroy -auto-approve` to tear down resources and prevent ongoing charges.

<FollowUp>
Would you like me to:
* Generate a **Mermaid.js diagram** version as well (which GitHub renders natively as an interactive visual chart inside `README.md`)
* Or help write a concise **Git commit message** for pushing this project to your repository?
</FollowUp>
