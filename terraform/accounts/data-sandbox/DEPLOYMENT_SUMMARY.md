# Hermes Data Sandbox Infrastructure Deployment Summary

**Date:** February 8, 2026  
**Environment:** data-sandbox  
**Stack:** Redpanda New VPC Deployment

## 📊 Deployment Overview

- ✅ **51 Resources to Add**
- ⚠️ **1 Resource to Change** (VPC peering tag update)
- 🚫 **0 Resources to Destroy**

---

## 🏗️ Architecture Overview (Building Analogy)

Think of this infrastructure as a **secure office building**:

```
🏢 VPC (1) = The Building (10.51.0.0/16)
   │
   ├── 🚪 Internet Gateway (1) = Main Entrance
   │   └── Two-way door: people can enter/exit
   │
   ├── 📦 6 Subnets = Floors
   │   ├── 3 Public Subnets = Ground Floor Lobby
   │   │   └── Resources here can have public IPs
   │   │
   │   └── 3 Private Subnets = Office Floors (No public access)
   │       └── Redpanda servers work here
   │
   ├── 🛡️ 3 NAT Gateways = Security Guards (located in public subnets)
   │   └── 📛 3 Elastic IPs = Name tags (fixed public IPs)
   │       └── Guards help private offices talk to outside world
   │
   ├── 📋 4 Route Tables = Maps/GPS Navigation
   │   ├── 1 Public Route Table (shared by all public subnets)
   │   │   └── Simple: everything → Internet Gateway
   │   │
   │   └── 3 Private Route Tables (one per availability zone)
   │       ├── 10.51.0.0/16 → local (within VPC)
   │       ├── 10.23.0.0/16 → Transit Gateway (to Chimera Dev)
   │       ├── S3 IPs → S3 Gateway Endpoint (fast lane)
   │       └── Everything else → NAT Gateway (internet)
   │
   ├── 🔗 6 Route Table Associations = Map Distribution
   │   ├── Give public map to 3 public subnets
   │   └── Give private maps to 3 private subnets
   │
   ├── 🚇 7 VPC Endpoints = Express Elevators (bypass internet)
   │   ├── 1 Gateway Endpoint (S3) - free, uses route tables
   │   └── 6 Interface Endpoints (EC2, SSM, etc.) - $43.20/month
   │
   └── 🌉 1 Transit Gateway Attachment = Bridge to Neighbor Building
       └── 3 Transit Gateway Routes (added to 3 private route tables)
```

**Key Traffic Flows:**
- 🎯 **To S3:** Private Subnet → S3 Gateway Endpoint (never touches NAT!)
- 🎯 **To PostgreSQL:** Private Subnet → Transit Gateway → Chimera Dev VPC
- 🎯 **To Internet:** Private Subnet → NAT Gateway → Internet Gateway
- 🎯 **Within VPC:** Direct communication (local routing)

---

## 📋 Quick Resource List

### Network Infrastructure (36 resources)
- 1 VPC (10.51.0.0/16)
- 6 Subnets (3 public, 3 private)
- 1 Internet Gateway
- 3 NAT Gateways
- 3 Elastic IPs
- 4 Route Tables
- 6 Route Table Associations
- 4 Routes (1 Internet Gateway, 3 NAT Gateway)
- 1 Security Group (VPC Endpoints only)
- 7 VPC Endpoints
- 1 Transit Gateway Attachment
- 3 Transit Gateway Routes

### Redpanda Infrastructure (4 resources)
- 1 Redpanda Resource Group
- 1 Redpanda Network (BYOC)
- 1 Redpanda Cluster
- 1 Redpanda Pipeline

### Storage (4 resources)
- 1 S3 Management Bucket
- 2 S3 Bucket Configurations (versioning, encryption)
- 1 DynamoDB State Table

### IAM & Security (3 resources)
- 1 IAM Role (S3 access)
- 1 IAM Policy (S3 access)
- 1 IAM Policy Attachment

### Tag Updates (1 resource)
- 1 VPC Peering Connection (name tag change)

---

## 🏗️ Detailed Resource Breakdown

### 1. New VPC Infrastructure (37 resources)

#### Core VPC Components (2 resources)

**What is a VPC?**  
A Virtual Private Cloud (VPC) is your isolated network in AWS where all your resources live. Think of it as your own private data center in the cloud.

**Why do we need this VPC?**  
- Redpanda BYOC (Bring Your Own Cloud) requires a dedicated VPC for security isolation
- Keeps Redpanda cluster traffic separate from other application traffic
- Allows fine-grained network control (routing, security groups, etc.)
- Provides private network space (10.51.0.0/16 = 65,536 IP addresses)

| Resource Type | Name | CIDR/Details |
|--------------|------|-------------|
| **VPC** | redpanda-cdc-vpc-data-sandbox-vpc | 10.51.0.0/16 |
| **Internet Gateway** | redpanda-cdc-vpc-data-sandbox-igw | Attached to VPC |

**What is an Internet Gateway?**  
A gateway that connects your VPC to the internet. Resources in public subnets can use it to communicate with the outside world.

**Why do we need it?**  
- NAT Gateways need it to download software updates and patches
- Allows Redpanda cluster to communicate with Redpanda Cloud control plane
- Required for initial setup and configuration downloads

#### Subnets (6 resources)

**What are Subnets?**  
Subnets divide your VPC into smaller network segments. Each subnet exists in one availability zone (AZ).

**Public Subnets (3):**
- `redpanda-cdc-vpc-data-sandbox-public-subnet-1` (10.51.1.0/24, AZ1)
- `redpanda-cdc-vpc-data-sandbox-public-subnet-2` (10.51.2.0/24, AZ2)
- `redpanda-cdc-vpc-data-sandbox-public-subnet-3` (10.51.3.0/24, AZ3)

**Private Subnets (3):**
- `redpanda-cdc-vpc-data-sandbox-private-subnet-1` (10.51.11.0/24, AZ1)
- `redpanda-cdc-vpc-data-sandbox-private-subnet-2` (10.51.12.0/24, AZ2)
- `redpanda-cdc-vpc-data-sandbox-private-subnet-3` (10.51.13.0/24, AZ3)

**Why Public AND Private Subnets?**
- **Public Subnets:** Have direct internet access via Internet Gateway
  - Used for: NAT Gateways (which need public IPs)
  - Traffic: Can be reached from internet AND can reach internet
  
- **Private Subnets:** No direct internet access (more secure)
  - Used for: Redpanda cluster nodes, sensitive data processing

#### NAT Gateways & Elastic IPs (6 resources)

**What is a NAT Gateway?**  
NAT (Network Address Translation) Gateway allows resources in private subnets to access the internet for updates/downloads, but prevents inbound internet connections.

**Why Do We Need NAT Gateways?**
- ✅ Redpanda needs to download software packages
- ✅ Access AWS services over the internet (if VPC endpoints aren't used)
- ❌ But we DON'T want internet traffic to reach our cluster directly

**Analogy:**  
Think of NAT Gateway as a one-way door:
- Inside → Outside: ✅ Allowed (Redpanda can make requests)
- Outside → Inside: ❌ Blocked (Internet cannot reach Redpanda)

**Why 3 NAT Gateways?**  
- **High Availability:** Each AZ needs its own NAT Gateway
- **Fault Tolerance:** If one AZ fails, other AZs still have internet access
- **Performance:** Reduces cross-AZ data transfer costs  
NAT (Network Address Translation) Gateway allows resources in private subnets to access the internet for outbound connections, but prevents the internet from initiating connections to them.

**Why Do We Need NAT Gateways?**  
Our Redpanda cluster runs in private subnets (for security), but it still needs to:
- ✅ Download software updates and security patches
- ✅ Communicate with Redpanda Cloud control plane (for management)
- ✅ Download container images and dependencies
- ✅ Access AWS services over the internet (if VPC endpoints aren't used)
- ❌ But we DON'T want internet traffic to reach our cluster directly

**Analogy:**  
Think of NAT Gateway as a one-way door:
- Inside → Outside: ✅ Allowed (Redpanda can make requests)
- Outside → Inside: ❌ Blocked (Internet cannot reach Redpanda)

**Why 3 NAT Gateways?**  
- **High Availability:** Each AZ needs its own NAT Gateway
- **Fault Tolerance:** If one AZ fails, other AZs still have internet access
- **Performance:** Reduces cross-AZ data transfer costs

**What are Elastic IPs?**  
Static, permanent public IP addresses. Each NAT Gateway needs one to communicate with the internet.

**Elastic IPs (3 resources):**
- `redpanda-cdc-vpc-data-sandbox-nat-eip-1`
- `redpanda-cdc-vpc-data-sandbox-nat-eip-2`
- `redpanda-cdc-vpc-data-sandbox-nat-eip-3`

**NAT Gateways (3 resources):**
- `redpanda-cdc-vpc-data-sandbox-nat-gateway-1` (AZ1 + EIP-1)
- `redpanda-cdc-vpc-data-sandbox-nat-gateway-2` (AZ2 + EIP-2)
- `redpanda-cdc-vpc-data-sandbox-nat-gateway-3` (AZ3 + EIP-3)

#### Route Tables & Routes (14 resources)

**What are Route Tables?**  
Route tables are like GPS directions for your network traffic. They tell traffic where to go based on the destination IP address.

**Why Do We Need Different Route Tables?**
- **Public Route Table:** Directs internet traffic to Internet Gateway
- **Private Route Tables (3):** Direct internet traffic to NAT Gateways (one per AZ)

**How Routes Work:**
```
Traffic Pattern: "I want to go to 8.8.8.8 (Google DNS)"

Public Subnet Route Table:
  └─ 0.0.0.0/0 → Internet Gateway → Direct to internet ✅

Private Subnet Route Table (AZ1):
  └─ 0.0.0.0/0 → NAT Gateway 1 → Internet Gateway → Internet ✅
```

Each private subnet in each AZ points to its own NAT Gateway (no cross-AZ traffic for cost savings).

**Route Tables (4 resources):**
- `redpanda-cdc-vpc-data-sandbox-public-rt` (1 public - shared by all public subnets)
- `redpanda-cdc-vpc-data-sandbox-private-rt-1` (private AZ1 → NAT-1)
- `redpanda-cdc-vpc-data-sandbox-private-rt-2` (private AZ2 → NAT-2)
- `redpanda-cdc-vpc-data-sandbox-private-rt-3` (private AZ3 → NAT-3)

**Routes (4 resources):**
- 1 public route → 0.0.0.0/0 via Internet Gateway (all internet traffic)
- 3 private routes → 0.0.0.0/0 via respective NAT Gateways (all internet traffic per AZ)

**Route Table Associations (6 resources):**
- 3 public subnet associations (attach subnets to public route table)
- 3 private subnet associations (attach each subnet to its AZ-specific private route table)

#### Security Groups (1 resource)

**What are Security Groups?**  
Security Groups are virtual firewalls that control inbound and outbound traffic to AWS resources. They work at the instance level.

**VPC Endpoints Security Group** (`redpanda-cdc-vpc-data-sandbox-vpc-endpoints-sg`):
- **Purpose:** Controls traffic to VPC endpoints (private AWS service connections)
- **Ingress:** HTTPS (443) from VPC CIDR (10.51.0.0/16) for AWS API calls
- **Egress:** All traffic
- **Why:** Allows private subnet resources to securely call AWS services (S3, Secrets Manager, SSM, etc.) without using the internet

**Note about Redpanda Node Security Group:**  
The Redpanda cluster nodes also have a security group, but it's **automatically created by the Redpanda provider** during cluster deployment, not defined in our Terraform code. This is part of Redpanda's BYOC (Bring Your Own Cloud) managed service approach.

#### VPC Endpoints (7 resources)

**What are VPC Endpoints?**  
VPC Endpoints allow your resources to connect to AWS services privately, without going through the internet or NAT Gateway.

**Why Do We Need VPC Endpoints?**
- **Security:** Traffic never leaves AWS network (more secure than internet)
- **Cost Savings:** Avoid NAT Gateway data transfer charges ($0.045/GB)
- **Performance:** Lower latency, faster connections
- **Reliability:** No dependency on internet connectivity

**Cost Example:**  
If Redpanda writes 1TB/month to S3:
- ❌ Via NAT Gateway: $45/month in data transfer fees
- ✅ Via S3 VPC Endpoint: $0/month (free!)

**Gateway vs Interface Endpoints:**
- **Gateway:** Free, used for S3 and DynamoDB
- **Interface:** $7.20/month each, used for other AWS services

**VPC Endpoints Created:**
1. **S3** (Gateway) - Free, for S3 data writes
2. **EC2** (Interface) - For EC2 API calls
3. **EC2 Messages** (Interface) - For Systems Manager Session Manager
4. **Secrets Manager** (Interface) - For retrieving database credentials
5. **SSM** (Interface) - For Systems Manager access
6. **SSM Messages** (Interface) - For Systems Manager Session Manager
7. **STS** (Interface) - For AWS Security Token Service (role assumption)

**Monthly Cost:** 6 interface endpoints × $7.20 = ~$43.20/month

#### Transit Gateway Attachment & Routes (4 resources)

#### Transit Gateway Attachment & Routes (4 resources)

**What is a Transit Gateway?**  
A Transit Gateway is like a "cloud router" that connects multiple VPCs and on-premises networks. Think of it as a network hub that allows different networks to talk to each other.

**Why Do We Need Transit Gateway?**  
Our Redpanda cluster needs to read data from Chimera database, which lives in a completely different VPC (the Chimera Dev VPC). Without Transit Gateway, these VPCs couldn't communicate.

**The Problem We're Solving:**
```
Redpanda VPC (10.51.0.0/16)  ❌  Chimera Dev VPC (10.23.0.0/16)
        ↓                                  ↓
  Can't talk directly!        Transit Gateway connects them!
```

**How It Works:**
1. **Attachment:** Connects our new Redpanda VPC to the existing Transit Gateway
2. **Routes:** Add routes telling traffic "to reach 10.23.0.0/16, go through Transit Gateway"
3. **Result:** Redpanda can now connect to Chimera database servers

**New VPC Attachment (1 resource):**
| Component | Details |
|-----------|---------|
| **Attachment** | hermes-data-sandbox-redpanda-cdc-new-tgw-attachment |
| **Transit Gateway ID** | tgw-0249a7fee2d516c33 (existing, shared) |
| **VPC CIDR** | 10.51.0.0/16 (our new Redpanda VPC) |
| **Subnets** | 3 private subnets (one per AZ) |
| **DNS Support** | Enabled (allows hostname resolution across VPCs) |

**Routes to Chimera Dev (3 routes):**  
Tell each private route table: "If you want to reach Chimera (10.23.0.0/16), send traffic to Transit Gateway"

- Route from private-rt-1 to 10.23.0.0/16 via Transit Gateway
- Route from private-rt-2 to 10.23.0.0/16 via Transit Gateway  
- Route from private-rt-3 to 10.23.0.0/16 via Transit Gateway

**Why 3 Routes?**  
Each AZ's private route table needs its own route entry.

---

### 2. Redpanda Infrastructure (4 resources)

**What is Redpanda?**  
Redpanda is a streaming data platform (like Kafka, but faster). We use it to capture database changes (CDC) and move them to S3 in real-time.

**Why Redpanda Cloud BYOC?**  
BYOC (Bring Your Own Cloud) means:
- ✅ Redpanda runs in OUR AWS account (we control security/networking)
- ✅ Redpanda manages the software (updates, scaling, monitoring)
- ✅ Best of both worlds: control + convenience

#### Resource Group (1 resource)
**What:** Logical grouping of related Redpanda resources  
**Why:** Organizes billing, permissions, and management in Redpanda Cloud console

- **Name:** chimera-cdc-new-vpc-rg
- **Purpose:** Groups all Chimera CDC resources together

#### Network (1 resource)
**What:** Tells Redpanda Cloud about our AWS network infrastructure  
**Why:** Redpanda needs to know which VPC, subnets, and storage to use when deploying the cluster

- **Name:** chimera-cdc-new-vpc-network
- **Type:** BYOC (Bring Your Own Cloud)
- **Region:** us-east-1
- **Cloud:** AWS
- **Customer Managed Resources:** 
  - VPC ARN (from new VPC)
  - 3 private subnet ARNs
  - DynamoDB table ARN (for cluster state)
  - S3 management bucket ARN

#### Cluster (1 resource)
**What:** The actual Redpanda cluster (compute nodes running Redpanda software)  
**Why:** This is the core streaming platform that runs our CDC pipeline

| Property | Value | What It Means |
|----------|-------|---------------|
| **Name** | chimera-cdc-new-vpc-cluster | Cluster identifier |
| **Type** | BYOC | Runs in our AWS account |
| **Version** | 25.3.5 | Redpanda software version |
| **Connection** | Private | No public internet access (secure) |
| **Tier** | tier-2-aws-v3-arm | Medium-sized ARM instances (cost-effective) |
| **Zones** | use1-az1, use1-az2, use1-az4 | 3 AZs for high availability |
| **Allow Deletion** | true | Can be deleted (safe for sandbox) |

**What Happens in This Cluster?**
1. Reads changes from Chimera PostgreSQL database
2. Transforms/processes the data
3. Writes to S3 in organized format

**Tags:**
- Environment: data-sandbox
- Purpose: chimera-cdc-to-s3

#### Pipeline (1 resource)
**What:** The CDC data pipeline configuration (source → transform → destination)  
**Why:** Defines how data flows from Chimera PostgreSQL to S3

| Property | Value |
|----------|-------|
| **Display Name** | chimera-cdc-new-vpc-pipeline |
| **Description** | Chimera PostgreSQL CDC to S3 pipeline (direct write, no Kafka) |
| **State** | stopped (initially) |
| **Resources** | 1 CPU core, 2GB memory |
| **Source** | PostgreSQL (Chimera database via CDC) |
| **Destination** | S3 bucket (redpanda-ingest-raw/new-vpc-cdc/) |

**Why "Stopped" Initially?**  
Allows us to test connectivity and configuration before starting data flow.

---

### 3. Storage (4 resources)

#### DynamoDB Table (1 resource)

**What:** DynamoDB table for tracking Redpanda BYOC cluster state  
**Why Redpanda Needs This:**
- Stores cluster metadata and configuration
- Tracks cluster health and status
- Coordinates distributed operations across nodes
- Required for BYOC deployments

- **Name:** hermes-data-sandbox-redpanda-cluster-state
- **Billing Mode:** Pay per request (no fixed capacity)
- **Hash Key:** id (partition key)
- **Purpose:** Track Redpanda BYOC cluster state and coordination

#### S3 Management Bucket (3 resources)

**What:** S3 bucket used by Redpanda Cloud to manage the cluster  
**Why Redpanda Needs This:**
- Stores cluster configuration files
- Holds software deployment artifacts
- Keeps logs and diagnostics
- Used for cluster bootstrap and updates

**Not for Data:**  
This is NOT where CDC data goes. This is infrastructure management only.

**Resources:**
1. **S3 Bucket:** hermes-data-sandbox-redpanda-management
2. **Versioning Configuration:** Enabled (can recover from accidental deletions)
3. **Encryption Configuration:** AES256 server-side encryption

---

### 4. IAM & Security (3 resources)

---

### 4. IAM & Security (3 resources)

**What are IAM Roles & Policies?**  
IAM (Identity and Access Management) controls WHO can do WHAT in AWS:
- **Policy:** Document listing allowed actions (e.g., "can write to S3")
- **Role:** Identity that can be assumed to get those permissions

**Why Do We Need These?**  
Redpanda pipeline needs permissions to write CDC data to S3 bucket.

#### Redpanda S3 Access (3 resources)

**What This Does:**  
Gives Redpanda pipeline permission to write CDC data to S3.

**IAM Policy (1 resource)** - `hermes-data-sandbox-redpanda-s3-access`:
**What:** List of allowed actions  
**Why:** Defines exactly what S3 operations are permitted
```json
Permissions:
- s3:ListBucket, s3:GetBucketLocation on redpanda-ingest-raw
  └─ Why: Redpanda needs to see if bucket exists and where it is
  
- s3:PutObject, s3:GetObject, s3:DeleteObject on redpanda-ingest-raw/new-vpc-cdc/*
  └─ Why: Write CDC files, read them back for verification, clean up old data
```

**IAM Role (1 resource)** - `hermes-data-sandbox-redpanda-s3-access`:
**What:** Identity that Redpanda assumes to get S3 permissions  
**Why:** Allows Redpanda to temporarily "become" this role and inherit its permissions
- Path: /service-roles/ (organized folder)
- Assume Role Policy: Redpanda service roles + EC2 service can use this role
- Trust: Only roles matching `redpanda-*` or `hermes-data-sandbox-redpanda-*` patterns

**IAM Role Policy Attachment (1 resource):**
**What:** Connects the policy to the role  
**Why:** Activates the permissions by attaching the S3 access policy to the Redpanda role

---

### 5. Tag Updates (1 resource)

**VPC Peering Connection Update:**
- **Resource:** estuary-to-default-vpc peering connection
- **Change:** Name tag update from "estuary-to-default-vpc-accepter" to "estuary-to-default-vpc"
- **Why:** Standardizing naming convention (no functional impact)

---

## 💰 Cost Estimate

### Monthly Recurring Costs

| Resource Type | Quantity | Unit Cost | Monthly Total |
|--------------|----------|-----------|---------------|
| **NAT Gateways** | 3 | $32.85/month | **$98.55** |
| **VPC Endpoints (Interface)** | 6 | $7.20/month | **$43.20** |
| **Elastic IPs** | 3 | $3.65/month | **$10.95** |
| **Transit Gateway Attachment** | 1 | $5.00/month | **$5.00** |
| **Redpanda Cluster (tier-2-arm)** | 1 | ~$200/month* | **$200.00** |
| **Data Transfer** | Variable | $0.045/GB | **$50-100** (est.) |

**Total Estimated Monthly Cost:** **~$407-457/month**

*Redpanda cluster cost is estimated; actual cost depends on throughput tier and usage.

### One-Time Costs
- DynamoDB table (pay-per-request): Negligible for low traffic
- S3 bucket storage: ~$0.023/GB/month (depends on data volume)

---

## 🚀 Next Steps

### After Deployment

1. **Verify VPC Setup**
   - Check VPC, subnets, and route tables are created correctly
   - Confirm Transit Gateway attachment is active
   - Test connectivity to Chimera Dev VPC

2. **Configure Redpanda**
   - Redpanda cluster will provision (takes 30-60 minutes)
   - Verify cluster is in "ready" state
   - Check network connectivity

3. **Test Pipeline**
   - Configure pipeline with Chimera database credentials
   - Start pipeline in stopped state
   - Monitor initial CDC snapshot
   - Verify data appears in S3

4. **Monitor & Optimize**
   - Set up CloudWatch alarms
   - Monitor NAT Gateway data transfer costs
   - Review VPC Flow Logs
   - Check Redpanda metrics in console

---

## 📝 Notes

- **Security:** All Redpanda resources are in private subnets with no direct internet access
- **High Availability:** Spread across 3 availability zones for fault tolerance
- **Cost Optimization:** VPC Endpoints reduce NAT Gateway costs for S3 traffic
- **Scalability:** Can easily scale Redpanda throughput tier as needed

---

**Terraform Command to Apply:**
```bash
cd terraform/accounts/data-sandbox
tofu plan  # Review one more time
tofu apply  # Apply changes
```  
    Why: Secrets are encrypted; need KMS key to decrypt them
    
  - **SSM managed instance core:**  
    Why: Secure remote access to instance for testing/debugging |
| **Subnets** | 3 private subnets |
| **DNS Support** | Enabled |

#### Routes to Chimera Dev (3 routes)
- Route to 10.23.0.0/16 (Chimera Dev) from each private route table

**Tags:**
- Component: redpanda-cdc
- VpcMode: new-vpc
- VpcCidr: 10.51.0.0/16

---

### 3. Redpanda Platform (4 resources)

#### Resource Group
- **Name:** chimera-cdc-new-vpc-rg
**What are EC2 Instances?**  
EC2 (Elastic Compute Cloud) instances are virtual servers in AWS. Think of them as computers running in the cloud.

**Why Do We Need 2 Different Instances?**  
Each serves a specific testing purpose before we trust production data to the pipeline:

1. **Chimera Access Test:** Verify network connectivity and permissions
2. **Chimera Dev Ingest Dry Run:** Test full CDC pipeline end-to-end (no real data written)

#### Chimera Access Test Instance (6 resources)

**Purpose:** Lightweight connectivity testing  
**What It Tests:**
- ✅ Can we reach Chimera database through Transit Gateway?
- ✅ Can we assume cross-account IAM role?
- ✅ Can we retrieve database credentials from Secrets Manager?

#### Network
- **Name:** chimera-cdc-new-vpc-network
- **Type:** BYOC (Bring Your Own Cloud)
- **Region:** us-east-1
- **Cloud:** AWS
- **Resources:** VPC, 3 private subnets, DynamoDB tabl

**Purpose:** Full end-to-end CDC pipeline testing  
**What It Tests:**
- ✅ Complete CDC data capture from Chimera
- ✅ Data transformation and processing
- ✅ Error handling and recovery
- ✅ Performance and resource usage
- ⚠️ Dry run mode: No actual data written to production S3e, S3 management bucket

#### Cluster
| Property | Value |
|----------|-------|
| **Name** | chimera-cdc-new-vpc-cluster |
| **Type** | BYOC |
| **Version** | 25.3.5 |
| **Connection** | Private |
| **Tier** | tier-2-aws-v3-arm |
| **Zones** | use1-az1, use1-az2, use1-az4 |
| **Allow Deletion** | true |

**Tags:**
- Environment: data-sandbox
- Purpose: chimera-cdc-to-s3

**Purpose:** Load and performance testing  
**What It Tests:**
- ✅ How does CDC pipeline handle 1000s of database changes/second?
- ✅ Does Redpanda cluster scale properly?
- ✅ What are the throughput limits?
- ✅ How does system behave under stress?

#### Pipeline
- **Name:** chimera-cdc-new-vpc-pipeline
- **Description:** Chimera PostgreSQL CDC to S3 pipeline (direct write, no Kafka)
- **State:** stopped (initial)
- **Resources:** 1000m CPU, 2Gi Memory
- **Source:** PostgreSQL (Chimera)
- **Destination:** S3

---

### 4. Storage Resources (4 resources)

#### S3 Management Bucket
- **Name:** hermes-data-sandbox-redpanda-management
- **Purpose:** Redpanda BYOC cluster management
- **Versioning:** Enabled
- **Encryption:** AES256
- **Force Destroy:** false

#### DynamoDB State Table
- **Name:** hermes-data-sandbox-redpanda-cluster-state
- **Billing Mode:** PAY_PER_REQUEST
- **Hash Key:** id
- **Purpose:** Track Redpanda BYOC cluster state

---

### 5. IAM Roles & Policies (11 resources)

#### Redpanda S3 Access (3 resources)

**IAM Policy** (`hermes-data-sandbox-redpanda-s3-access`):
```json
Permissions:
- s3:ListBucket, s3:GetBucketLocation on redpanda-ingest-raw
- s3:PutObject, s3:GetObject, s3:DeleteObject on redpanda-ingest-raw/new-vpc-cdc/*
```

**IAM Role** (`hermes-data-sandbox-redpanda-s3-access`):
- Path: /service-roles/
- Assume Role: Redpanda service roles + EC2 service
- Attached Policy: S3 access policy above

#### Chimera Access Test Role (2 resources)
- **Role:** hermes-data-sandbox-chimera-access-test
- **Instance Profile:** hermes-data-sandbox-chimera-access-test
- **Permissions:**
  - Assume Chimera cross-account role (with external ID)
  - RDS describe operations
  - SSM managed instance core

#### Chimera Dev Ingest Dry Run Role (3 resources)
- **Role:** hermes-data-sandbox-chimera-dev-ingest-dry-run-role
- **Instance Profile:** hermes-data-sandbox-chimera-dev-ingest-dry-run-profile
- **Permissions:**
  - Cross-account Chimera DB access
  - Secrets Manager access (cross-account)
  - KMS decrypt for Chimera secrets
  - SSM managed instance core

---

#### JMeter EC2 Role (3 resources)

**What This Does:**  
Gives the JMeter load testing instance basic remote access permissions.

**Why We Need This:**  
JMeter generates synthetic database traffic to test how Redpanda handles high load.

**What is JMeter?**  
Load testing tool that simulates many users/applications hitting Chimera database simultaneously.

- **Role:** hermes-data-sandbox-jmeter-role
- **Instance Profile:** hermes-data-sandbox-jmeter-profile
- **Permissions:**
  - **SSM managed instance core:**  
    Why: Remote access to instance to run load tests and monitor results

---

### 6. EC2 Instances (14 resources)

**What are EC2 Instances?**  
EC2 (Elastic Compute Cloud) instances are virtual servers in AWS. Think of them as computers running in the cloud.

**Why Do We Need 3 Different Instances?**  
Each serves a specific testing purpose before we trust production data to the pipeline:

1. **Chimera Access Test:** Verify network connectivity and permissions
2. **Chimera Dev Ingest Dry Run:** Test full CDC pipeline end-to-end (no real data written)
3. **JMeter Load Test:** Verify performance under heavy load

#### Chimera Access Test Instance (3 resources)
| Property | Value |
|----------|-------|
| **Name** | hermes-data-sandbox-chimera-access-test |
| **AMI** | Amazon Linux 2 (ami-026992d753d5622bc) |
| **Instance Type** | t3.small |
| **Subnet** | Estuary VPC private subnet (subnet-0c8103d5c6c4ca2b3) |
| **Public IP** | No |
| **IAM Profile** | hermes-data-sandbox-chimera-access-test |
| **Key Pair** | hermes-jmeter-apasha |
| **Purpose** | Chimera connectivity testing |

**Security Group Rules:**
- Ingress: SSH (22) from VPC (10.0.0.0/16)
- Egress: All traffic

**Root Volume:**
- Type: gp3
- Size: 20 GB
- Encrypted: true

---

#### Chimera Dev Ingest Dry Run Instance (3 resources)

**Purpose:** Full end-to-end CDC pipeline testing  
**What It Tests:**
- ✅ Complete CDC data capture from Chimera
- ✅ Data transformation and processing
- ✅ Error handling and recovery
- ✅ Performance and resource usage
- ⚠️ Dry run mode: No actual data written to production S3

| Property | Value |
|----------|-------|
| **Name** | hermes-data-sandbox-chimera-dev-ingest-dry-run-ec2 |
| **AMI** | Amazon Linux 2023 (ami-04fdc0a2bb4908035) |
| **Instance Type** | t3.xlarge |
| **Subnet** | Estuary VPC private subnet (subnet-0c8103d5c6c4ca2b3) |
| **Public IP** | No |
| **IAM Profile** | hermes-data-sandbox-chimera-dev-ingest-dry-run-profile |
| **Monitoring** | Enabled |
| **Purpose** | Chimera dev ingest dry run testing |

**Security Group** (`hermes-data-sandbox-chimera-dev-ingest-dry-run-sg`):
- Ingress: SSH (22) from anywhere
- Egress: All traffic

**Root Volume:**
- Type: gp3
- Size: 50 GB
- Encrypted: true

---

#### JMeter Load Testing Instance (8 resources)

**Purpose:** Load and performance testing  
**What It Tests:**
- ✅ How does CDC pipeline handle 1000s of database changes/second?
- ✅ Does Redpanda cluster scale properly?
- ✅ What are the throughput limits?
- ✅ How does system behave under stress?

| Property | Value |
|----------|-------|
| **Name** | hermes-data-sandbox-jmeter-ec2 |
| **AMI** | Amazon Linux 2023 (ami-04fdc0a2bb4908035) |
| **Instance Type** | t3.xlarge |
| **Subnet** | Default VPC public subnet (subnet-0a200eb7006fa08c4) |
| **Public IP** | Yes |
| **IAM Profile** | hermes-data-sandbox-jmeter-profile |
| **Monitoring** | Enabled |
| **Purpose** | Load testing |

**Security Group** (`hermes-data-sandbox-jmeter-sg`):
- Ingress: SSH (22) from anywhere
- Ingress: PostgreSQL (5432) to Hermes Aurora (via SG reference)
- Egress: All traffic

**Root Volume:**
- Type: gp3
- Size: 30 GB
- Encrypted: true

---

### 7. Tag Update (1 change, not addition)

#### VPC Peering Connection Tag Update
**Resource:** `module.estuary_to_default_vpc_peering.aws_vpc_peering_connection.this`  
**Connection ID:** pcx-06aed7b09a5b5a898  
**Change:** Name tag update
- **Before:** `estuary-to-default-vpc-accepter`
- **After:** `estuary-to-default-vpc`

**Impact:** ✅ Zero service disruption (metadata-only change)

---

## 🏷️ Common Tags Applied

All resources include:
```yaml
CostCenter: engineering
Owner: data-eng-team
Component: redpanda-cdc (where applicable)
ManagedBy: terraform
```

Environment-specific tags:
- **Environment:** data-sandbox
- **Purpose:** Varies by resource (byoc-vpc, chimera-cdc-to-s3, etc.)

---

## 🔐 Security Highlights

### Network Security
- ✅ Private subnets for all Redpanda infrastructure
- ✅ NAT gateways for outbound internet access
- ✅ VPC endpoints to avoid internet routing for AWS services
- ✅ Transit Gateway for secure Chimera database connectivity

### Instance Security
- ✅ IMDSv2 required on all EC2 instances
- ✅ EBS encryption enabled on all volumes
- ✅ SSM Session Manager for secure access (no SSH keys required)
- ✅ Instance profiles with least-privilege IAM policies

### Data Security
- ✅ S3 bucket encryption (AES256)
- ✅ S3 versioning enabled
- ✅ Cross-account access with external IDs for Chimera

---

## 📦 New Outputs Available

After deployment, these outputs will be available:

### Network Outputs
- `redpanda_vpc_config` - VPC ID, subnet IDs, CIDR blocks
- `new_vpc_tgw_attachment_id` - Transit Gateway attachment ID
- `new_vpc_route_count` - Number of routes to Chimera

### Redpanda Outputs
- `redpanda_cluster_id` - Cluster identifier
- `redpanda_cluster_api_url` - API endpoint (sensitive)
- `redpanda_kafka_brokers` - Broker endpoints
- `redpanda_network_id` - Network identifier
- `redpanda_pipeline_id` - Pipeline identifier
- `redpanda_connection_info` - Full connection details (sensitive)

### IAM Outputs
- `redpanda_s3_access_role_arn` - Role ARN for S3 access
- `redpanda_s3_access_policy_arn` - Policy ARN

### EC2 Instance Outputs
- `chimera_access_test_instance_id` - Test instance ID
- `chimera_access_test_private_ip` - Private IP
- `chimera_jmeter_instance_id` - JMeter instance ID
- `chimera_jmeter_connection_info` - Connection details

---

## 💰 Cost Considerations

### Significant Cost Items
1. **NAT Gateways:** 3 × $32/month = ~$96/month + data transfer
2. **Redpanda Cluster:** tier-2-aws-v3-arm pricing (varies by usage)
3. **EC2 Instances:**
   - t3.xlarge × 2 = ~$120/month (if running 24/7)
   - t3.small × 1 = ~$15/month
4. **VPC Endpoints:** 7 × $7/month = ~$49/month + data transfer
5. **Transit Gateway:** Data transfer charges apply

### Optimization Opportunities
- Stop EC2 instances when not in use
- Consider reducing NAT Gateway count (development environments)
- Monitor VPC endpoint usage vs. cost

---

## ✅ Pre-Deployment Checklist

- [ ] AWS credentials configured for data-sandbox account
- [ ] Terraform/OpenTofu version compatible
- [ ] Redpanda Cloud API credentials available
- [ ] Chimera cross-account access verified
- [ ] Transit Gateway configuration confirmed
- [ ] Backup/rollback plan documented
- [ ] Team notified of deployment window
- [ ] Monitoring/alerting configured

---

## 🚀 Deployment Command

```bash
# Initialize with module updates
aws-vault exec data-sandbox -- tofu init -upgrade

# Review plan
aws-vault exec data-sandbox -- tofu plan -out=deployment.tfplan

# Apply changes
aws-vault exec data-sandbox -- tofu apply deployment.tfplan
```

---

## 📞 Support & Contacts

- **Team:** Data Engineering
- **Owner:** data-eng-team
- **Cost Center:** engineering
- **Documentation:** See [NEW_VPC_DEPLOYMENT_INVENTORY.md](NEW_VPC_DEPLOYMENT_INVENTORY.md) for full details

---

**Generated:** February 8, 2026  
**Stack:** hermes/terraform/accounts/data-sandbox  
**Version:** DATA-1667/Terraforming-redpanda
