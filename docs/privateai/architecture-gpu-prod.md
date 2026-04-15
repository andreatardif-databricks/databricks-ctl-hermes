# Private AI — Service Architecture (GPU Prod)

**Last updated:** 2026-04-15
**AWS account:** `ctl-databricks` (`135624721198`)
**Region:** `us-east-1`
**Terraform:** `terraform/accounts/ctl-databricks/shared-infrastructure/private_ai_gpu_prod.tf`

---

## Overview

The GPU prod service is the primary Private AI deployment called by Databricks prod pipelines. It runs the `gpu-text` container image on NVIDIA T4 GPU instances, providing 14–23× the throughput of equivalent CPU deployments for PII detection workloads.

The service lives in the EKS VPC (`vpc-03574976db8518e98`) — the same VPC Databricks prod pipelines already route to — behind an internal NLB.

| Property | Value |
|---|---|
| Endpoint (post PR 2 cutover) | `http://private-ai.private.ctl-prod.ctlinternal.org` |
| Current endpoint (PR 1 soak) | New NLB DNS directly — no DNS alias yet |
| Container image | `905418297396.dkr.ecr.us-east-1.amazonaws.com/privacy-private-ai:v4-gpu-text` |
| License | Secrets Manager — `private-ai/gpu/ctl-prod/license` (ID 805, expires 2027-03-22) |

**Relationship to dev:** The GPU prod service is a parallel entry in the same `shared-infrastructure` Terraform stack as the [CPU dev service](architecture-cpu-dev.md), using the same EC2 and NLB modules, different VPC and instance type.

---

## Why EC2 + NLB, Not EKS

The production service previously ran in EKS cluster `ah-exp-eks-iHjGjZ8N`, set up by a former team member (`privateai-historical` repo, no Terraform state). Kubernetes solves problems this workload does not have:

- Private AI is a **single stateless container per machine** — the vendor explicitly prohibits running multiple containers per node
- There are no inter-service calls, no service discovery, no rolling deployment coordination
- The one K8s capability relevant here (routing traffic to GPU instances) is handled in three Terraform lines with an NLB

Beyond being unnecessary, EKS introduced active failures: the LB controller IRSA trust pointed at a deleted OIDC provider, making the NLB unmodifiable. With no Terraform state, nothing could be safely changed or destroyed.

The dev environment proved the simpler pattern works. This migration brings prod to parity.

---

## Infrastructure Topology

```mermaid
flowchart TB
    subgraph workspaces["Databricks Workspaces (post PR 2)"]
        PROD["ctl-prod\n<prod-cidr>"]
        STAGE["ctl-stage\n<stage-cidr>"]
    end

    R53["Route53 A alias\nprivate-ai.private.ctl-prod.ctlinternal.org\n(added in PR 2)"]

    subgraph ctl_db["AWS ctl-databricks — 135624721198 (EKS VPC)"]
        NLB["NLB: hermes-ctl-databricks-private-ai-gpu-prod\nTCP :80 → target :8080\nsubnets: us-east-1a + us-east-1b"]

        subgraph az1["us-east-1a — subnet-0d20cebd0e24acc7f"]
            NA["node-a\ng4dn.2xlarge\nNVIDIA T4"]
            NC["node-c\ng4dn.2xlarge\nNVIDIA T4"]
        end

        subgraph az2["us-east-1b — subnet-0c186083a8567202d"]
            NB["node-b\ng4dn.2xlarge\nNVIDIA T4"]
        end

        SM["Secrets Manager\nprivate-ai/gpu/ctl-prod/license"]
        ECR["ECR — 905418297396\nprivacy-private-ai:v4-gpu-text"]
        VPC_EP["SSM / ECR VPC Interface Endpoints\nctl-prod-us-east-1-default-sg"]
    end

    PROD -->|HTTP :80 via VPC peering| NLB
    STAGE -->|HTTP :80 via VPC peering| NLB
    R53 -->|alias| NLB
    NLB -->|round-robin TCP :8080| NA & NC & NB
    NA & NC & NB -.->|GetSecretValue on boot + restart| SM
    NA & NC & NB -.->|ECR pull :443 on start| ECR
    NA & NC & NB -.->|SSM session| VPC_EP
```

> **PR 1 state:** NLB is provisioned but receives no traffic. EKS cluster remains active and serving. DNS alias and cross-workspace CIDRs are added in PR 2.

---

## Component Breakdown

### EC2 Instances

| Property | Value |
|---|---|
| Count | 3 (node-a, node-b, node-c) |
| Instance type | `g4dn.2xlarge` |
| vCPU | 8 |
| Memory | 32 GB |
| GPU | NVIDIA T4 — 16 GB VRAM, compute capability 7.5 |
| AZ placement | node-a + node-c in us-east-1a, node-b in us-east-1b |
| AMI | AWS Deep Learning Base OSS Nvidia Driver GPU AMI (Amazon Linux 2023) |
| Root volume | 150 GB gp3 (vendor minimum: 100 GB) |
| Container | Docker, `privacy-private-ai:v4-gpu-text` from ECR |
| Listen port | `:8080` |
| Name pattern | `privacy-ctl-databricks-private-ai-gpu-prod-{node}-ec2` |

The vendor requires exactly **one container per machine** — running multiple containers per GPU results in severely degraded performance. One node = one container is the natural state of plain EC2 + Docker and requires no special scheduling rules (unlike K8s).

GPU throughput at `HIGH_AUTOMATIC` accuracy: **~12,100 words/sec per node**, ~36,300 words/sec aggregate for 3 nodes. This is 14–23× faster than equivalent CPU instances.

### Network Load Balancer

| Property | Value |
|---|---|
| Name | `hermes-ctl-databricks-private-ai-gpu-prod` |
| Type | Internal NLB |
| Listener | TCP :80 → TCP :8080 (no TLS — matches existing EKS NLB behavior) |
| Target type | `instance` |
| Health check | `HTTP GET /healthz :8080`, interval 30s, healthy threshold 2 |
| Target port | `8080` |
| Subnets | us-east-1a (`subnet-0d20cebd0e24acc7f`) + us-east-1b (`subnet-0c186083a8567202d`) |
| PR 1 ingress | EKS VPC CIDR only |
| PR 2 ingress | + ctl-prod and ctl-stage workspace CIDRs |

No TLS: the service is internal-only, within a single AWS account and VPC. The existing EKS NLB was also unencrypted HTTP/80 — Databricks pipelines already call it that way. Unlike the dev CPU service, no ACM certificate is needed here.

### License — Secrets Manager

| Property | Value |
|---|---|
| Secret name | `private-ai/gpu/ctl-prod/license` |
| Managed by | Terraform (`aws_secretsmanager_secret.private_ai_gpu_license`) |
| Value | Set manually via CLI — never enters Terraform state or git |
| Current license | ID 805, tier: pro, expires 2027-03-22 04:00 UTC |

The EKS deployment stored the license in a K8s ConfigMap (`pai-license`), mounted into the container at `/app/license/license.json`. Secrets Manager is the EC2 equivalent — same runtime-injection model, same operational behaviour.

On every container start or restart, the systemd service fetches the secret from Secrets Manager before launching Docker. License rotation requires no image rebuild:

```bash
# 1. Update secret with new license
aws secretsmanager put-secret-value \
  --secret-id private-ai/gpu/ctl-prod/license \
  --secret-string file://license.json \
  --region us-east-1

# 2. Restart containers (or use the GHA workflow)
aws ssm send-command \
  --document-name "AWS-RunShellScript" \
  --targets "Key=tag:Service,Values=private-ai-gpu" "Key=tag:Stage,Values=prod" \
  --parameters 'commands=["systemctl restart private-ai"]' \
  --max-concurrency 1 --region us-east-1
```

### DNS (Post PR 2)

| Property | Value |
|---|---|
| Record | `private-ai.private.ctl-prod.ctlinternal.org` |
| Type | A (alias) |
| Target | GPU prod NLB |
| Added in | PR 2 — after 24h healthy soak on new EC2 instances |

---

## Network and Security Model

```mermaid
flowchart TB
    subgraph ctl_prod_vpc["ctl-prod VPC — <prod-cidr>"]
        SPARK["Databricks Executor\nHTTP :80"]
    end

    subgraph eks_vpc["EKS VPC — vpc-03574976db8518e98"]
        subgraph nlb_sg["NLB Security Group\nInbound :80 from EKS VPC CIDR\n(+ workspace CIDRs in PR 2)"]
            NLB["NLB :80"]
        end

        subgraph ec2_sg["EC2 Security Group (per node)\nInbound :8080 from NLB SG only"]
            EC2["EC2 :8080"]
        end

        subgraph egress["EC2 Egress"]
            HTTPS_OUT["TCP :443 → 0.0.0.0/0\nECR pull + Secrets Manager + license phone-home"]
            DNS_OUT["UDP :53 → 0.0.0.0/0\nDNS"]
        end

        VPC_EP_SG["VPC Endpoint SG\nctl-prod-us-east-1-default-sg (sg-000adc34c9ca4b74f)\nSelf-referencing ingress only\necr.api, ecr.dkr, ssm, ssmmessages, secretsmanager"]
    end

    SPARK -->|VPC peering| NLB
    NLB -->|TCP :8080| EC2
    EC2 --> HTTPS_OUT & DNS_OUT
    EC2 -.->|member of default SG| VPC_EP_SG
```

**No internet access in this VPC.** ECR pulls, SSM, and Secrets Manager all go through VPC interface endpoints. EC2 instances must be members of `ctl-prod-us-east-1-default-sg` to reach them — this was confirmed during the 2026-03-21 license incident when a temporary EC2 without that SG had no SSM connectivity.

**Circular dependency:** The NLB → EC2 ingress rule cannot be created at the same time as the EC2 security group because the NLB SG ID is computed and not known at plan time. Broken by `module.private_ai_gpu_nlb_ingress` — a separate `security_group_rule` applied after both modules exist.

---

## ECR Cross-Account Pull

The `privacy-private-ai` image lives in account `905418297396` (`shared-infra`). EC2 instances run in `135624721198` (`ctl-databricks`). Cross-account pull requires both halves:

1. **EC2 IAM instance role** — `AmazonEC2ContainerRegistryReadOnly` managed policy on each node's instance profile.
2. **ECR repository policy** (in `905418297396`) — must grant `ecr:GetDownloadUrlForLayer`, `ecr:BatchGetImage`, `ecr:BatchCheckLayerAvailability` to the EC2 instance role ARN in `135624721198`.

The ECR repo policy is owned by the `shared-infra` account. Confirm it covers the GPU prod instance role before PR 1 apply.

---

## Terraform Structure

```
terraform/accounts/ctl-databricks/shared-infrastructure/
├── private_ai_gpu_prod.tf             # All GPU prod resources
│   ├── data.aws_vpc                   # Resolves EKS VPC CIDR dynamically
│   ├── data.aws_security_group        # Looks up ctl-prod-us-east-1-default-sg
│   ├── locals                         # AMI filter + Secrets Manager IAM policy
│   ├── aws_secretsmanager_secret      # License secret shell (value set manually)
│   ├── module.private_ai_gpu          # for_each → 3× g4dn.2xlarge EC2 instances
│   ├── module.private_ai_gpu_nlb_ingress  # for_each → NLB→EC2 ingress (breaks circ dep)
│   └── module.private_ai_gpu_nlb      # NLB + TCP:80 listener + instance targets
├── user-data-gpu.sh.tftpl             # GPU boot script — nvidia runtime, license fetch, systemd unit
└── terraform.tfvars                   # private_ai_gpu_* variables; image tag v4-gpu-text
```

### Adding or Removing Nodes

Node count is controlled by `private_ai_gpu_subnet_ids` in `terraform.tfvars`. Adding a node: add an entry. Removing: delete the entry. Security group rules and NLB targets expand or contract automatically via `for_each`. The NLB's `distinct()` on subnet values ensures it only spans the two unique subnets regardless of how many nodes share them.

---

## GHA Workflows

Both workflows live in `.github/workflows/` and use the existing `hermes-us-east-1-github-actions` OIDC role.

### `deploy-private-ai-gpu.yml`

Triggered manually when Limina releases a new base image version.

1. Pulls vendor base image from Azure CR (`crprivateaiprod.azurecr.io`)
2. Builds `Dockerfile.gpu-text` — injects license from `PRIVATE_AI_LICENSE_JSON` GHA secret
3. Pushes to ECR (`905418297396`)
4. SSM rolling deploy: `docker pull` + `systemctl restart private-ai` — one instance at a time

`skip-build=true` + `image-tag` input deploys an existing ECR tag without rebuilding.

> **Note:** `Dockerfile.gpu-text` and the `private-ai/` build context must be present in Hermes. Currently in `wakanda-data-pipeline` — move as part of the Wakanda → Hermes migration.

### `rotate-private-ai-gpu-license.yml`

Triggered manually when Limina issues a new license. No image rebuild.

1. Reads `PRIVATE_AI_LICENSE_JSON` from Hermes repo secrets
2. Writes it to `private-ai/gpu/ctl-prod/license` in Secrets Manager
3. SSM rolling restart — one instance at a time; each restart fetches the new license before launching the container

**Required:** `PRIVATE_AI_LICENSE_JSON` must be added to Hermes repo secrets (currently only in `wakanda-data-pipeline`).

---

## Operational Notes

### Instance Access

No public IP, no SSH keys. Access via SSM Session Manager:

```bash
aws ssm start-session --target <instance-id> --region us-east-1
```

Instances must be members of `ctl-prod-us-east-1-default-sg` for SSM to work (VPC endpoint access). This is configured in Terraform.

### Health Verification

```bash
# NLB target health — all 3 should be healthy
aws elbv2 describe-target-health \
  --target-group-arn <arn> --region us-east-1 \
  --query 'TargetHealthDescriptions[*].{id:Target.Id,state:TargetHealth.State}'

# GPU active check via NLB (from within VPC)
curl -s http://<nlb-dns>/healthz | jq '.gpu'
# Expected: true

# End-to-end PII scrub
curl -s http://<nlb-dns>/process/text \
  -H 'Content-Type: application/json' \
  -d '{"text":["My name is John and my SSN is 123-45-6789"],"link_batch":false}'
```

The correct API path is `/process/text` — not `/v3/process/text` (returns 404).

### License Rotation

Use `rotate-private-ai-gpu-license.yml` in GitHub Actions. Steps:

1. Save the new `license.json` to the `PRIVATE_AI_LICENSE_JSON` Hermes repo secret
2. Run `rotate-private-ai-gpu-license.yml` → `ctl-prod` → restart-instances: true
3. Workflow updates Secrets Manager and restarts all 3 instances one at a time
4. Verify `/healthz` returns `"license_valid": true` on each node after restart

No image rebuild, no Terraform apply, no instance replacement.

### Image Updates (New Limina Version)

Run `deploy-private-ai-gpu.yml`:

1. Update `PRIVATE_AI_LICENSE_JSON` in Hermes repo secrets if the new image requires a new license
2. Run workflow → build job pulls new vendor base image and pushes to ECR
3. Deploy job restarts instances one at a time via SSM — each restart pulls the new image tag

To pin to a specific existing tag: set `skip-build=true` and `image-tag=<tag>`.

### Pipeline Endpoint Change (PR 2 action)

The prod Databricks pipeline calls Private AI via a hardcoded EKS NLB URL in Wakanda:

```
wakanda/etl-jobs/configs/jobs-configuration/ctl-prod/ctl-prod-jobs-configs.yaml
```

```yaml
# Current (line 119) — EKS NLB, raw AWS ELB DNS, cannot be repointed
url: "http://k8s-default-privatea-96977435a6-b2036a4974482d61.elb.us-east-1.amazonaws.com:80"

# Target (line 120, currently commented out)
# url: "https://private-ai.private.ctl-prod.ctlinternal.org:443"
```

**PR 2 change:** uncomment and adjust line 120 to match the new NLB (HTTP, no TLS):

```yaml
url: "http://private-ai.private.ctl-prod.ctlinternal.org"
```

The `&privateai_base_params` YAML anchor is shared by both `platformdb_incremental_job_privateai` and `alchemer_transformation_job_privateai` — one line change covers both jobs.

The old EKS NLB URL (`k8s-default-privatea-96977435a6-...`) is an AWS-assigned ELB DNS name tied to the K8s `LoadBalancer` Service. It cannot be redirected or repointed. It remains reachable until PR 3 (EKS decommission), at which point it becomes permanently unreachable.

---

## Migration History

| Date | Change |
|---|---|
| ~2025-03-17 | EKS cluster `ah-exp-eks-iHjGjZ8N` provisioned by Ammar Harris (`privateai-historical` repo) |
| 2026-03-21 | License expiry incident — discovered EKS cluster was the actual prod service; updated license via K8s API from temp EC2 |
| 2026-04-15 | PR 1: EC2/NLB provisioned in Hermes (CrisisTextLine/hermes#680) — no traffic, EKS still serving |
| PR 2 (pending) | Route53 alias created; `ctl-prod-jobs-configs.yaml` URL updated from EKS NLB to `private-ai.private.ctl-prod.ctlinternal.org`; EKS node group drained |
| PR 3 (pending) | EKS cluster decommissioned via AWS CLI; old EKS NLB deleted after 2-week traffic confirm |
