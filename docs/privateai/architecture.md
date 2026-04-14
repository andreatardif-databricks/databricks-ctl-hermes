# Private AI — Service Architecture (ctl-dev)

**Last updated:** 2026-04-14  
**AWS account:** `ctl-databricks` (`135624721198`)  
**Region:** `us-east-1`  
**Terraform:** `terraform/accounts/ctl-databricks/shared-infrastructure/private_ai.tf`

---

## Overview

Private AI is a self-hosted PII detection and anonymisation service run as a Docker container on EC2. The Alchemy `platform` pipeline calls it to scrub personally identifiable information from free-text database columns before writing to the silver layer.

The service is shared across two Databricks workspaces:

| Workspace | VPC CIDR | Pipelines |
|---|---|---|
| `ctl-dev` | `10.171.0.0/16` | `platform-silver-dlt-pipeline` |
| `ctl-external-contractors` | `10.201.0.0/16` | `platform-silver-dlt-pipeline` (v4c) |

Both workspaces resolve to the same DNS endpoint:  
`https://private-ai.private.ctl-dev.ctlinternal.org`

---

## Why NLB, Not ALB

The initial Fargate-backed service used an Application Load Balancer (ALB). The EC2 migration switched to a **Network Load Balancer (NLB)** for two reasons:

1. **Idle timeout.** ALBs enforce a hard idle timeout (60s default, 4000s max). Private AI requests can run 30–200s depending on text length and batch size. An ALB tuned for this range bleeds TCP connections from unrelated services sharing the same balancer. NLBs have no idle timeout constraint — TCP connections stay open as long as the client holds them.

2. **PrivateLink compatibility.** The future Databricks Serverless access path (Option A) requires the service to be exposed via a VPC Endpoint Service, which AWS only supports behind an NLB. Starting with NLB now avoids a subsequent migration.

---

## Infrastructure Topology

```mermaid
flowchart TB
    subgraph workspaces["Databricks Workspaces"]
        DEV["ctl-dev\n10.171.0.0/16"]
        CTR["ctl-contractors\n10.201.0.0/16"]
    end

    R53["Route53 A alias\nprivate-ai.private.ctl-dev.ctlinternal.org"]

    subgraph ctl_db["AWS ctl-databricks — 135624721198"]
        NLB["NLB: hermes-ctl-databricks-private-ai\nACM TLS :443 → target :8080\nsubnets: us-east-1a + us-east-1b"]

        subgraph az1["us-east-1a — subnet-0bcd02955639d0edd"]
            NA["node-a\nm7i.xlarge\n10.171.28.191"]
            NC["node-c\nm7i.xlarge"]
            NE["node-e\nm7i.xlarge"]
        end

        subgraph az2["us-east-1b — subnet-06ff7f615fb1193fc"]
            NB["node-b\nm7i.xlarge\n10.171.57.130"]
            ND["node-d\nm7i.xlarge"]
            NF["node-f\nm7i.xlarge"]
        end

        ECR["ECR — 905418297396\nprivacy-private-ai image"]
        SSM["SSM / SSM Messages\nVPC Interface Endpoints"]
    end

    DEV -->|HTTPS :443 via VPC peering| NLB
    CTR -->|HTTPS :443 via VPC peering| NLB
    R53 -->|alias + evaluate_target_health| NLB
    NLB -->|round-robin :8080| NA & NC & NE & NB & ND & NF
    NA & NC & NE & NB & ND & NF -.->|ECR pull :443 on start| ECR
    NA & NC & NE & NB & ND & NF -.->|SSM session| SSM
```

---

## Component Breakdown

### EC2 Instances

| Property | Value |
|---|---|
| Count | 6 (node-a through node-f) |
| Instance type | `m7i.xlarge` |
| vCPU | 4 (Intel Xeon Sapphire Rapids — AMX + AVX-512 enabled) |
| Memory | 16 GB |
| AZ placement | 3 nodes × us-east-1a, 3 nodes × us-east-1b |
| Container | Docker, `privacy-private-ai` image from ECR |
| Listen port | `:8080` |
| Accuracy mode | `HIGH_AUTOMATIC` |
| Name pattern | `privacy-ctl-databricks-private-ai-{node}-ec2` |

Each node runs one container instance. Private AI on CPU processes **one request at a time** per container (vendor recommendation). Adding nodes is the correct horizontal scaling unit — not upsizing instance types.

### Network Load Balancer

| Property | Value |
|---|---|
| Name | `hermes-ctl-databricks-private-ai` |
| Type | Internal NLB |
| Listeners | TLS :443 → TCP :8080 |
| TLS certificate | ACM — `private-ai.private.ctl-dev.ctlinternal.org` |
| Target type | `ip` (instance private IPs, not instance IDs) |
| Health check | `HTTP GET /healthz :8080`, interval 30s, healthy threshold 2 |
| Target port | `8080` |
| Subnets | One per AZ — us-east-1a + us-east-1b |

The NLB terminates TLS using the ACM certificate and forwards plaintext TCP to `:8080` on the EC2 targets.

### DNS

| Property | Value |
|---|---|
| Record | `private-ai.private.ctl-dev.ctlinternal.org` |
| Type | A (alias) |
| Target | `hermes-ctl-databricks-private-ai-*.elb.us-east-1.amazonaws.com` |
| `evaluate_target_health` | `true` — Route53 will not resolve to unhealthy NLB |
| Managed by | `module.private_ai_dns` in `private_ai.tf` |

DNS cutover from the previous Fargate ALB was completed 2026-04-14 via CrisisTextLine/hermes#676.

---

## Network and Security Model

```mermaid
flowchart TB
    subgraph ctl_dev_vpc["ctl-dev VPC — 10.171.0.0/16"]
        SPARK["Spark Executor\nHTTPS :443"]
    end

    subgraph ctl_contractors_vpc["ctl-contractors VPC — 10.201.0.0/16"]
        SPARK2["Spark Executor\nHTTPS :443"]
    end

    subgraph shared_infra["ctl-databricks account"]
        subgraph nlb_sg["NLB Security Group\nAllow inbound :443 from 10.171.0.0/16 + 10.201.0.0/16"]
            NLB["NLB :443"]
        end

        subgraph ec2_sg["EC2 Security Group (per node)\nAllow inbound :8080 from NLB SG only"]
            EC2["EC2 :8080"]
        end

        subgraph egress["EC2 Egress"]
            HTTPS_OUT["TCP :443 → 0.0.0.0/0\nECR pull + Private AI licensing"]
            DNS_OUT["UDP :53 → 0.0.0.0/0\nDNS"]
        end

        VPC_EP_SG["VPC Endpoint SG (default SG)\nSelf-referencing ingress only\necr.api, ecr.dkr, ssm, ssmmessages"]
    end

    SPARK -->|VPC peering| NLB
    SPARK2 -->|VPC peering| NLB
    NLB -->|TCP :8080| EC2
    EC2 --> HTTPS_OUT & DNS_OUT
    EC2 -.->|member of default SG| VPC_EP_SG
```

**Key constraint:** The NLB → EC2 security group ingress rule cannot be created at the same time as the EC2 security group, because the NLB SG ID is a computed value (not known at plan time). This circular dependency is broken by `module.private_ai_nlb_ingress`, which runs as a separate `aws_security_group_rule` after both the EC2 and NLB modules have been created.

**VPC endpoint membership:** EC2 instances are added to the `ctl-dev-us-east-1-default-sg` security group. This SG allows self-referencing ingress only — meaning members can reach each other. The VPC interface endpoints (ecr.api, ecr.dkr, ssm, ssmmessages) restrict ingress to that same SG, so EC2 nodes satisfy the endpoint's inbound rule automatically without any explicit rules.

---

## ECR Cross-Account Pull

The `privacy-private-ai` container image lives in account `905418297396`. The EC2 instances run in account `135624721198`. Cross-account ECR pull is enabled via:

1. **EC2 IAM instance role** — `AmazonEC2ContainerRegistryReadOnly` managed policy attached to each node's instance profile.
2. **ECR repository policy** (in `905418297396`) — grants `ecr:GetDownloadUrlForLayer`, `ecr:BatchGetImage`, `ecr:BatchCheckLayerAvailability` to the EC2 instance role ARN in `135624721198`.

Both halves must be in place for the image pull to succeed.

---

## Terraform Structure

```
terraform/accounts/ctl-databricks/shared-infrastructure/
├── private_ai.tf                  # All Private AI resources
│   ├── data.aws_security_group    # VPC endpoint SG lookup
│   ├── module.private_ai          # for_each over private_ai_subnet_ids → EC2 instances
│   ├── module.private_ai_nlb_ingress  # for_each → NLB→EC2 ingress rules (breaks circ dep)
│   ├── module.private_ai_nlb      # NLB + TLS listener + targets
│   └── module.private_ai_dns      # Route53 A alias record
├── private_ai_dev_vpc_peering.tf  # VPC peering: ctl-dev ↔ ctl-contractors
├── user-data.sh.tftpl             # Docker pull + run on EC2 boot
└── terraform.tfvars               # private_ai_subnet_ids map (node name → subnet ID)
```

### Adding or Removing Nodes

The number of EC2 instances is controlled entirely by the `private_ai_subnet_ids` map in `terraform.tfvars`. Adding a node: add an entry. Removing: delete the entry. Everything else — security group rules, NLB targets, peering route tables — expands or contracts automatically via `for_each`.

**One constraint:** the NLB requires unique subnets per AZ. If multiple nodes share a subnet (e.g., node-a and node-c are both in us-east-1a), `distinct()` is applied to `values(var.private_ai_subnet_ids)` before passing to the NLB module. This is already in place as of CrisisTextLine/hermes#677.

---

## Operational Notes

### Instance Access

EC2 instances are in private subnets with no public IP. Shell access is via **AWS Systems Manager Session Manager** — no bastion, no SSH keys required.

```bash
aws ssm start-session --target <instance-id> --region us-east-1
```

All six nodes have SSM connectivity via the VPC interface endpoints.

### Image Updates

To deploy a new container image:

1. Push the new tag to ECR (`905418297396`).
2. Update `private_ai_image_tag` in `terraform.tfvars`.
3. Merge to `main` — Spacelift applies the change, which updates the `user_data` template hash.
4. Terraform replaces each EC2 instance (rolling, one at a time) to pick up the new `user_data`.

### Health Verification

```bash
# Check NLB target health for all 6 nodes
aws elbv2 describe-target-health \
  --target-group-arn <arn> \
  --region us-east-1

# Direct health check on a specific node (from within VPC)
curl -s http://10.171.28.191:8080/healthz
```

Expected: all 6 targets report `healthy` within 60s of instance boot.
