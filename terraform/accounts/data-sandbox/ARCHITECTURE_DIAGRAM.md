# Redpanda New VPC Infrastructure Architecture

## 🏗️ Complete Resource Connection Diagram (51 Resources + 1 Update)

```mermaid
graph TB
    subgraph "Internet"
        IGW[Internet Gateway]
    end

    subgraph "VPC: 10.51.0.0/16"
        subgraph "Public Subnets"
            PubSub1[Public Subnet 1<br/>10.51.1.0/24 AZ1]
            PubSub2[Public Subnet 2<br/>10.51.2.0/24 AZ2]
            PubSub3[Public Subnet 3<br/>10.51.3.0/24 AZ3]
            
            NAT1[NAT Gateway 1<br/>+ EIP-1]
            NAT2[NAT Gateway 2<br/>+ EIP-2]
            NAT3[NAT Gateway 3<br/>+ EIP-3]
        end
        
        subgraph "Private Subnets"
            PrivSub1[Private Subnet 1<br/>10.51.11.0/24 AZ1]
            PrivSub2[Private Subnet 2<br/>10.51.12.0/24 AZ2]
            PrivSub3[Private Subnet 3<br/>10.51.13.0/24 AZ3]
            
            RedpandaNodes[Redpanda Cluster Nodes<br/>tier-2-aws-v3-arm<br/>3 AZs]
        end
        
        subgraph "Route Tables"
            PubRT[Public Route Table<br/>Shared by all public subnets]
            PrivRT1[Private RT 1<br/>AZ1 → NAT-1]
            PrivRT2[Private RT 2<br/>AZ2 → NAT-2]
            PrivRT3[Private RT 3<br/>AZ3 → NAT-3]
        end
        
        subgraph "Security Groups"
            VPCSG[VPC Endpoints SG<br/>Inbound: 443 from 10.51.0.0/16<br/>Outbound: All]
            RedpandaSG[Redpanda Node SG<br/>Auto-created by BYOC]
        end
        
        subgraph "VPC Endpoints"
            S3EP[S3 Gateway Endpoint<br/>FREE]
            EC2EP[EC2 Interface Endpoint]
            EC2MsgEP[EC2 Messages Endpoint]
            SecretsEP[Secrets Manager Endpoint]
            SSMEP[SSM Endpoint]
            SSMMsgEP[SSM Messages Endpoint]
            STSEP[STS Endpoint]
        end
    end
    
    subgraph "Transit Gateway"
        TGW[Transit Gateway<br/>tgw-0249a7fee2d516c33]
        TGWA[TGW Attachment<br/>New VPC]
    end
    
    subgraph "Chimera Dev VPC: 10.23.0.0/16"
        ChimeraDB[(Chimera PostgreSQL<br/>Database)]
    end
    
    subgraph "Redpanda Cloud"
        RG[Resource Group<br/>chimera-cdc-new-vpc-rg]
        RN[Network<br/>chimera-cdc-new-vpc-network]
        RC[Cluster<br/>chimera-cdc-new-vpc-cluster]
        RP[Pipeline<br/>chimera-cdc-new-vpc-pipeline]
    end
    
    subgraph "AWS Storage"
        S3Mgmt[S3 Management Bucket<br/>hermes-data-sandbox-<br/>redpanda-management<br/>+ Versioning + Encryption]
        DDB[(DynamoDB Table<br/>redpanda-cluster-state)]
        S3Data[S3 Data Bucket<br/>redpanda-ingest-raw]
    end
    
    subgraph "IAM Security"
        Role[IAM Role<br/>redpanda-s3-access]
        Policy[IAM Policy<br/>S3 Write Permissions]
        Attach[Policy Attachment]
    end
    
    %% Internet connectivity
    IGW --> PubRT
    PubRT --> PubSub1
    PubRT --> PubSub2
    PubRT --> PubSub3
    
    %% NAT Gateways in public subnets
    PubSub1 --> NAT1
    PubSub2 --> NAT2
    PubSub3 --> NAT3
    
    %% Private subnet routing through NAT
    PrivRT1 --> NAT1
    PrivRT2 --> NAT2
    PrivRT3 --> NAT3
    
    %% Route table associations
    PrivRT1 --> PrivSub1
    PrivRT2 --> PrivSub2
    PrivRT3 --> PrivSub3
    
    %% Redpanda nodes in private subnets
    PrivSub1 --> RedpandaNodes
    PrivSub2 --> RedpandaNodes
    PrivSub3 --> RedpandaNodes
    
    %% Transit Gateway connections
    PrivRT1 -.->|Route to<br/>10.23.0.0/16| TGWA
    PrivRT2 -.->|Route to<br/>10.23.0.0/16| TGWA
    PrivRT3 -.->|Route to<br/>10.23.0.0/16| TGWA
    TGWA --> TGW
    PrivSub1 --> TGWA
    PrivSub2 --> TGWA
    PrivSub3 --> TGWA
    TGW --> ChimeraDB
    
    %% VPC Endpoints connections
    VPCSG --> S3EP
    VPCSG --> EC2EP
    VPCSG --> EC2MsgEP
    VPCSG --> SecretsEP
    VPCSG --> SSMEP
    VPCSG --> SSMMsgEP
    VPCSG --> STSEP
    
    PrivSub1 --> S3EP
    PrivSub2 --> S3EP
    PrivSub3 --> S3EP
    
    %% Redpanda Cloud hierarchy
    RG --> RN
    RN --> RC
    RC --> RP
    
    %% Redpanda Cloud connections to AWS
    RN -.->|Registers VPC<br/>Subnets<br/>Storage| PrivSub1
    RN -.->|Registers| PrivSub2
    RN -.->|Registers| PrivSub3
    RN -.->|Registers| S3Mgmt
    RN -.->|Registers| DDB
    
    RC --> RedpandaNodes
    
    %% Pipeline connections
    RP -.->|Reads CDC| ChimeraDB
    RP -.->|Writes Data| S3Data
    RedpandaNodes --> RP
    
    %% Storage connections
    RedpandaNodes --> S3EP
    S3EP --> S3Mgmt
    S3EP --> S3Data
    RedpandaNodes --> DDB
    
    %% IAM connections
    Policy --> Attach
    Attach --> Role
    Role -.->|Assumed by| RedpandaNodes
    Role -.->|Grants access| S3Data
    
    %% Security group associations
    RedpandaSG -.->|Protects| RedpandaNodes
    
    style IGW fill:#e1f5ff
    style NAT1 fill:#fff4e1
    style NAT2 fill:#fff4e1
    style NAT3 fill:#fff4e1
    style RedpandaNodes fill:#ffe1f5
    style RC fill:#ffe1f5
    style RP fill:#ffe1f5
    style S3Mgmt fill:#e1ffe1
    style S3Data fill:#e1ffe1
    style DDB fill:#e1ffe1
    style TGW fill:#f0e1ff
    style ChimeraDB fill:#ffe1e1
```

## 📊 Resource Count by Category

### Network Infrastructure (37 resources)
```
VPC Infrastructure:
├── VPC (1)
├── Internet Gateway (1)
├── Subnets (6)
│   ├── Public (3) - 10.51.1-3.0/24
│   └── Private (3) - 10.51.11-13.0/24
├── NAT Gateways (3)
│   └── One per AZ for high availability
├── Elastic IPs (3)
│   └── One per NAT Gateway
├── Route Tables (4)
│   ├── Public (1) - Shared by all public subnets
│   └── Private (3) - One per AZ
├── Route Table Associations (6)
│   ├── Public associations (3)
│   └── Private associations (3)
├── Routes (4)
│   ├── Internet Gateway Route (1) - Public RT
│   └── NAT Gateway Routes (3) - One per private RT
├── Security Groups (1)
│   └── VPC Endpoints SG (Redpanda Node SG auto-created by BYOC)
└── VPC Endpoints (7)
    ├── S3 Gateway (1) - FREE
    └── Interface Endpoints (6) - $43.20/month
        ├── EC2
        ├── EC2 Messages
        ├── Secrets Manager
        ├── SSM
        ├── SSM Messages
        └── STS

Transit Gateway:
├── TGW Attachment (1) - Connects to tgw-0249a7fee2d516c33
└── TGW Routes (3) - 10.23.0.0/16 → TGW in each private RT
```

### Redpanda Infrastructure (4 resources)
```
Redpanda Cloud:
├── Resource Group (1)
├── Network (1)
├── Cluster (1)
└── Pipeline (1)
```

### Storage (4 resources)
```
Storage:
├── DynamoDB Table (1)
└── S3 Management Bucket (3)
    ├── Bucket (1)
    ├── Versioning Config (1)
    └── Encryption Config (1)
```

### IAM & Security (3 resources)
``` - Name standardization (no functional impact)
    └── estuary-to-default-vpc peering connection
IAM:
├── Role (1)
├── Policy (1)
└── Policy Attachment (1)
```

### Tag Updates (1 resource)
```
Updates:
└── VPC Peering Tag (1)
```

## 🔄 Data Flow Diagram

```mermaid
sequenceDiagram
    participant Chimera as Chimera PostgreSQL<br/>(10.23.0.0/16)
    participant TGW as Transit Gateway
    participant Redpanda as Redpanda Cluster<br/>(Private Subnets)
    participant Pipeline as CDC Pipeline
    participant S3EP as S3 VPC Endpoint
    participant S3 as S3 Bucket<br/>(redpanda-ingest-raw)
    participant DDB as DynamoDB<br/>(Cluster State)
    participant IAM as IAM Role<br/>(S3 Access)
    
    Note over Chimera,S3: 1. Database Change Detection
    Chimera->>TGW: Database change occurs
    TGW->>Redpanda: Forward via Transit Gateway
    Redpanda->>Pipeline: Capture CDC event
    
    Note over Chimera,S3: 2. Permission Verification
    Pipeline->>IAM: Request S3 write permissions
    IAM-->>Pipeline: Grant temporary credentials
    
    Note over Chimera,S3: 3. State Management
    Pipeline->>DDB: Update pipeline state
    DDB-->>Pipeline: Acknowledge
    
    Note over Chimera,S3: 4. Data Processing & Storage
    Pipeline->>Pipeline: Transform CDC data
    Pipeline->>S3EP: Write to S3 (private)
    S3EP->>S3: Store in new-vpc-cdc/
    S3-->>Pipeline: Confirm write
    
    Note over Chimera,S3: 5. Continuous Monitoring
    Redpanda->>DDB: Report cluster health
    Pipeline->>Chimera: Continue monitoring changes
```

## 🌐 Network Traffic Flows

```mermaid
graph LR
    subgraph "Inbound from Internet"
        A[Internet] -->|Blocked| B[Private Subnets]
    end
    
    subgraph "Outbound to Internet"
        C[Private Subnets] -->|Allowed| D[NAT Gateway]
        D --> E[Internet Gateway]
        E --> F[Internet]
    end
    
    subgraph "AWS Services (Private)"
        G[Private Subnets] -->|HTTPS| H[VPC Endpoints]
        H --> I[AWS Services<br/>S3, Secrets, SSM, etc.]
    end
    
    subgraph "Cross-VPC Communication"
        J[Private Subnets] -->|10.23.0.0/16| K[Transit Gateway]
        K --> L[Chimera Dev VPC]
        L --> M[PostgreSQL Database]
    end
    
    style B fill:#ffe1e1
    style C fill:#e1ffe1
    style G fill:#e1ffe1
    style J fill:#e1ffe1
```

## 🔐 Security Layers

```mermaid
graph TD
    A[Public Internet] -->|❌ Blocked| B[Private Subnets]
    B -->|✅ Outbound Only| C[NAT Gateways]
    C --> D[Internet Gateway]
    
    B -->|✅ Private Connection| E[VPC Endpoints]
    E --> F[AWS Services]
    
    B -->|✅ Authorized Traffic| G[Transit Gateway]
    G --> H[Chimera Dev VPC]
    
    I[Security Groups] -.->|Control Traffic| B
    J[IAM Roles] -.->|Control Permissions| B
    K[VPC Isolation] -.->|Network Boundary| B
    
    style A fill:#ffe1e1
    style B fill:#e1ffe1
    style I fill:#fff4e1
    style J fill:#fff4e1
    style K fill:#fff4e1
```

## 💡 Key Design Decisions

### High Availabilityuse1-az1, use1-az2, use1-az4
- **Redundant NAT Gateways**: One per AZ to avoid single point of failure
- **Multiple Subnets**: Public and private subnets in each AZ
- **Independent Routing**: Each AZ has its own private route table and NAT Gateway

### Security
- **Private Deployment**: Redpanda nodes have no public IP addresses
- **VPC Endpoints**: Private connection to AWS services (no internet required)
- **Least Privilege IAM**: Role only has permissions for specific S3 bucket path
- **Transit Gateway**: Controlled access to Chimera database
- **Security Group Rules**:
  - ❌ Inbound: Deny all except VPC internal (10.51.0.0/16)
  - ✅ Outbound: Allow all (but no public IPs, so safe)
  - ✅ Stateful: Response traffic automatically allowed

### Cost Optimization
- **S3 Gateway Endpoint**: Free (saves NAT Gateway costs for S3 traffic)
  - Example: 1TB/month to S3 via NAT = $45, via Endpoint = $0
- **ARM-based Instances**: tier-2-aws-v3-arm is more cost-effective than x86
- **Pay-per-request DynamoDB**: No fixed capacity costs
- **Interface Endpoints**: $43.20/month but saves NAT costs for frequent API calls

### Performance
- **Per-AZ NAT Gateways**: No cross-AZ data transfer for internet-bound traffic
- **VPC Endpoints**: Lower latency than internet routing
- **Private Connection**: Direct network path to Chimera database via TGW
- **Longest Prefix Match Routing**: S3 traffic uses most specific route (VPC Endpoint)
- **Private Connection**: Direct network path to Chimera database via TGW

## 📋 Resource Dependencies

**Creation Order (Terraform handles automatically):**

1. **VPC & Internet Gateway** (independent)
2. **Subnets** (depends on VPC)
3. **Route Tables** (depends on VPC)
4. **Internet Gateway Routes** (depends on IGW + Route Tables)
5. **Elastic IPs** (independent)
6. **NAT Gateways** (depends on EIPs + Public Subnets)
7. **NAT Gateway Routes** (depends on NAT Gateways + Route Tables)
8. **Security Groups** (depends on VPC)
9. **VPC Endpoints** (depends on VPC + Subnets + Security Groups)
10. **Transit Gateway Attachment** (depends on VPC + Subnets)
11. **Transit Gateway Routes** (depends on TGW Attachment + Route Tables)
12. **S3 Management Bucket** (independent)
13. **DynamoDB Table** (independent)
14. **IAM Policy** (independent)
15. **IAM Role** (independent)
16. **IAM Policy Attachment** (depends on Role + Policy)
17. **Redpanda Resource Group** (independent)
18. **Redpanda Network** (depends on VPC + Subnets + S3 + DynamoDB)
19. **Redpanda Cluster** (depends on Network + Resource Group)
20. **Redpanda Pipeline** (depends on Cluster)

---

**Total Resources:** 51 to add + 1 to change = 52 operations
