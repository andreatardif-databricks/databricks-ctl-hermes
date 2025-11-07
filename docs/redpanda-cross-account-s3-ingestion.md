# Redpanda Cross-Account S3 Ingestion

This module creates an S3 bucket in the ctl-databricks account for Redpanda data ingestion from the data-sandbox account.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│ AWS Account: data-sandbox (851725615284)                       │
│                                                                 │
│  Redpanda Cluster (EKS)                                        │
│  └── Role: redpanda-cloud-storage-manager-d3s1m116d6ke8a40a370│
│      └── Assumes via OIDC/Web Identity                        │
│                                                                 │
│      Writes to S3 ────────────────────────┐                   │
└────────────────────────────────────────────┼───────────────────┘
                                             │
                      Cross-Account IAM      │
                                             ▼
┌─────────────────────────────────────────────────────────────────┐
│ AWS Account: ctl-databricks (135624721198)                     │
│                                                                 │
│  S3 Bucket: data-sandbox-redpanda-ingest-raw                  │
│  └── Bucket Policy:                                            │
│      ├── Write: Redpanda role (data-sandbox)                  │
│      └── Read: Databricks instance profile (ctl-databricks)   │
│                                                                 │
│  Databricks Workspaces (ctl-dev, ctl-external-contractors)    │
│  └── Read from S3 for ETL processing                          │
└─────────────────────────────────────────────────────────────────┘
```

## Components

### Module: `redpanda-cross-account-s3`
Creates:
- S3 bucket with versioning disabled (following DMS pattern)
- Server-side encryption (AES256)
- Public access block
- Bucket policy for cross-account access

### Bucket Policy Permissions
- **Redpanda Role** (write access):
  - `s3:ListBucket`
  - `s3:GetBucketLocation`
  - `s3:PutObject`
  - `s3:PutObjectTagging`
  - `s3:DeleteObject`

- **Databricks Instance Profile** (read access):
  - `s3:ListBucket`
  - `s3:GetBucketLocation`
  - `s3:GetObject`
  - `s3:GetObjectVersion`

## Deployment

### Prerequisites
1. AWS credentials configured for ctl-databricks account
2. Databricks instance profile ARN (update in `terraform.tfvars`)

### Steps

1. **Initialize Terraform**:
   ```bash
   cd terraform/accounts/ctl-databricks/shared-infrastructure
   terraform init
   ```

2. **Update Variables** (if needed):
   Edit `terraform.tfvars` to set the correct `databricks_instance_profile_arn`.

3. **Plan**:
   ```bash
   terraform plan
   ```

4. **Apply**:
   ```bash
   terraform apply
   ```

5. **Note the outputs**:
   ```bash
   terraform output
   ```

## Configuration for Redpanda

After the bucket is created, configure Redpanda Connect or S3 Sink Connector to write to:
- **Bucket**: `data-sandbox-redpanda-ingest-raw`
- **Region**: `us-east-1`
- **Role ARN**: `arn:aws:iam::851725615284:role/redpanda-cloud-storage-manager-d3s1m116d6ke8a40a370`

### Example Redpanda Connect Configuration
```yaml
output:
  aws_s3:
    bucket: data-sandbox-redpanda-ingest-raw
    path: ${! timestamp_unix() }/data-${! uuid_v4() }.json
    region: us-east-1
    # Role will be assumed automatically via EKS OIDC
```

### Example S3 Sink Connector Configuration
```json
{
  "name": "s3-sink-connector",
  "config": {
    "connector.class": "com.redpanda.kafka.connect.s3.S3SinkConnector",
    "s3.bucket.name": "data-sandbox-redpanda-ingest-raw",
    "s3.region": "us-east-1",
    "topics": "your-topic-name",
    "format.class": "io.confluent.connect.s3.format.json.JsonFormat",
    "flush.size": "1000"
  }
}
```

## Security Considerations

- **No credentials stored**: All access via IAM roles
- **Least privilege**: Redpanda can only write, Databricks can only read
- **Cross-account isolation**: ctl-databricks owns and controls the bucket
- **Audit trail**: All access logged in CloudTrail
- **Encryption**: Server-side encryption enabled (AES256)

## Troubleshooting

### Access Denied Errors
1. Verify the Redpanda role ARN matches: `arn:aws:iam::851725615284:role/redpanda-cloud-storage-manager-d3s1m116d6ke8a40a370`
2. Check CloudTrail logs in both accounts
3. Verify bucket policy is applied correctly

### Databricks Cannot Read
1. Verify the Databricks instance profile ARN is correct
2. Check that the instance profile is attached to Databricks clusters
3. Review bucket policy permissions

## Related Resources

- DMS Cross-Account Setup: `terraform-root-module/terraform/logicalgroups/data-pipeline/platformdb-ingestion-databricks/`
- Architecture Diagram: `hermes/docs/platformdb-dms-cross-account-architecture.md`
