# Airbyte on EKS Deployment Guide

This directory contains Helm values files for deploying Airbyte on Amazon EKS.

## Prerequisites

### 1. Local Tools Installation

```bash
# Install kubectl
brew install kubectl

# Install Helm
brew install helm

# Install k9s (optional but highly recommended)
brew install k9s

# Verify installations
kubectl version --client
helm version
```

### 2. AWS Infrastructure

Ensure the EKS cluster is deployed via Terraform:

```bash
cd terraform/accounts/data-sandbox
tofu init
tofu plan
tofu apply
```

### 3. S3 Buckets for Airbyte Storage

Create S3 buckets for logs and state (or update in [values-sandbox.yaml](values-sandbox.yaml)):

```bash
# Create buckets
aws s3 mb s3://hermes-data-sandbox-airbyte-logs --region us-east-1
aws s3 mb s3://hermes-data-sandbox-airbyte-state --region us-east-1

# Enable versioning for state bucket (recommended)
aws s3api put-bucket-versioning \
  --bucket hermes-data-sandbox-airbyte-state \
  --versioning-configuration Status=Enabled

# Enable encryption
aws s3api put-bucket-encryption \
  --bucket hermes-data-sandbox-airbyte-logs \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-bucket-encryption \
  --bucket hermes-data-sandbox-airbyte-state \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
```

## Deployment Steps

### 1. Connect to EKS Cluster

```bash
# Get cluster name from Terraform output
cd terraform/accounts/data-sandbox
tofu output cluster_id

# Configure kubectl
aws eks update-kubeconfig --region us-east-1 --name hermes-data-sandbox-eks

# Verify connection
kubectl get nodes
kubectl get namespaces
```

### 2. Add Airbyte Helm Repository

```bash
# Add Airbyte Helm chart repository
helm repo add airbyte https://airbytehq.github.io/helm-charts

# Update repository
helm repo update airbyte

# Search for available chart versions
helm search repo airbyte/airbyte --versions | head -10
```

### 3. Review and Update Configuration

Edit [values-sandbox.yaml](values-sandbox.yaml) and update:

- [ ] S3 bucket names (`global.logs.s3.bucket` and `global.state.s3.bucket`)
- [ ] PostgreSQL password (`postgresql.auth.postgresPassword`)
- [ ] Load balancer settings (if restricting IP access)
- [ ] Resource limits (based on workload)

```bash
# Open in editor
code values-sandbox.yaml
# or
vim values-sandbox.yaml
```

### 4. Install Airbyte

```bash
# Create namespace
kubectl create namespace airbyte

# Install Airbyte using Helm
helm install airbyte airbyte/airbyte \
  --namespace airbyte \
  --values values-sandbox.yaml \
  --timeout 10m \
  --wait

# Monitor deployment
kubectl get pods -n airbyte -w
```

### 5. Access Airbyte UI

```bash
# Get LoadBalancer URL (may take a few minutes)
kubectl get svc -n airbyte airbyte-webapp-svc

# Example output:
# NAME                  TYPE           CLUSTER-IP      EXTERNAL-IP                             PORT(S)
# airbyte-webapp-svc    LoadBalancer   10.100.123.45   abc123-1234567890.us-east-1.elb.amazonaws.com   80:31234/TCP

# Access UI at: http://<EXTERNAL-IP>
```

**Default Credentials:**
- Username: `airbyte`
- Password: `password`

**⚠️ IMPORTANT: Change the default password immediately!**

## Post-Deployment Configuration

### 1. Verify All Pods are Running

```bash
# Check pod status
kubectl get pods -n airbyte

# Expected pods:
# - airbyte-webapp
# - airbyte-server
# - airbyte-worker
# - airbyte-temporal
# - airbyte-cron
# - airbyte-bootloader (completed)
# - postgresql
# - connector-builder-server

# Check logs if any pod is failing
kubectl logs -n airbyte <pod-name>
```

### 2. Configure IRSA (IAM Roles for Service Accounts)

For production, use IRSA instead of storing AWS credentials:

**a. Create IAM Policy for S3 Access:**

```bash
# Create policy document
cat > airbyte-s3-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket",
        "s3:GetBucketLocation"
      ],
      "Resource": [
        "arn:aws:s3:::hermes-data-sandbox-airbyte-logs",
        "arn:aws:s3:::hermes-data-sandbox-airbyte-state"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject"
      ],
      "Resource": [
        "arn:aws:s3:::hermes-data-sandbox-airbyte-logs/*",
        "arn:aws:s3:::hermes-data-sandbox-airbyte-state/*"
      ]
    }
  ]
}
EOF

# Create IAM policy
aws iam create-policy \
  --policy-name hermes-data-sandbox-airbyte-s3-access \
  --policy-document file://airbyte-s3-policy.json
```

**b. Create IRSA Role (via Terraform recommended)** - Add to your EKS module or create manually.

**c. Update values.yaml:**
```yaml
serviceAccount:
  annotations:
    eks.amazonaws.com/role-arn: "arn:aws:iam::851725615284:role/hermes-data-sandbox-airbyte-irsa"

global:
  logs:
    s3:
      authenticationType: "instanceProfile"
  state:
    s3:
      authenticationType: "instanceProfile"
```

**d. Upgrade Helm release:**
```bash
helm upgrade airbyte airbyte/airbyte -n airbyte -f values-sandbox.yaml
```

### 3. Set Up Storage Class (if not using default)

```bash
# Create gp3 storage class (recommended for AWS)
cat <<EOF | kubectl apply -f -
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
provisioner: ebs.csi.aws.com
parameters:
  type: gp3
  encrypted: "true"
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
EOF
```

## Upgrades

### Upgrade Airbyte Version

```bash
# Check current version
helm list -n airbyte

# Check available versions
helm search repo airbyte/airbyte --versions | head -10

# Update repo
helm repo update airbyte

# Upgrade to latest version
helm upgrade airbyte airbyte/airbyte \
  -n airbyte \
  -f values-sandbox.yaml \
  --timeout 10m

# Upgrade to specific version
helm upgrade airbyte airbyte/airbyte \
  -n airbyte \
  -f values-sandbox.yaml \
  --version 0.50.0 \
  --timeout 10m
```

### Update Configuration Only

```bash
# After editing values-sandbox.yaml
helm upgrade airbyte airbyte/airbyte \
  -n airbyte \
  -f values-sandbox.yaml
```

## Troubleshooting

### Check Pod Logs

```bash
# List all pods
kubectl get pods -n airbyte

# View logs for specific pod
kubectl logs -n airbyte <pod-name>

# Follow logs in real-time
kubectl logs -n airbyte <pod-name> -f

# View previous container logs (if pod crashed)
kubectl logs -n airbyte <pod-name> --previous
```

### Check Events

```bash
# See recent events in namespace
kubectl get events -n airbyte --sort-by='.lastTimestamp'

# Describe pod for detailed info
kubectl describe pod -n airbyte <pod-name>
```

### Common Issues

**1. Pods stuck in Pending:**
```bash
# Check node resources
kubectl top nodes

# Check PVC status
kubectl get pvc -n airbyte

# Describe PVC for issues
kubectl describe pvc -n airbyte <pvc-name>
```

**2. LoadBalancer stuck in Pending:**
```bash
# Check service
kubectl describe svc -n airbyte airbyte-webapp-svc

# Verify AWS Load Balancer Controller is installed
kubectl get deployment -n kube-system aws-load-balancer-controller
```

**3. Database connection issues:**
```bash
# Check PostgreSQL pod
kubectl logs -n airbyte airbyte-postgresql-0

# Connect to PostgreSQL pod
kubectl exec -it -n airbyte airbyte-postgresql-0 -- psql -U airbyte
```

### Use k9s for Interactive Troubleshooting

```bash
# Launch k9s
k9s -n airbyte

# Key shortcuts:
# :pods - view pods
# :logs - view logs
# :describe - describe resource
# d - delete resource
# l - view logs
# ctrl-d - delete
```

### Port Forward for Local Access (Alternative to LoadBalancer)

```bash
# Port forward webapp to localhost
kubectl port-forward -n airbyte svc/airbyte-webapp-svc 8000:80

# Access at: http://localhost:8000
```

## Monitoring

### Resource Usage

```bash
# Pod resource usage
kubectl top pods -n airbyte

# Node resource usage
kubectl top nodes

# Detailed pod metrics
kubectl describe pod -n airbyte <pod-name> | grep -A 5 "Limits\|Requests"
```

### Check Airbyte Sync Jobs

```bash
# List all jobs
kubectl get jobs -n airbyte

# Check pod created by job
kubectl get pods -n airbyte | grep airbyte-sync

# View job logs
kubectl logs -n airbyte job/<job-name>
```

## Backup and Recovery

### Backup PostgreSQL Database

```bash
# Exec into PostgreSQL pod
kubectl exec -n airbyte airbyte-postgresql-0 -- pg_dump -U airbyte airbyte > airbyte-backup.sql

# Or using port-forward
kubectl port-forward -n airbyte airbyte-postgresql-0 5432:5432
pg_dump -h localhost -U airbyte airbyte > airbyte-backup.sql
```

### Backup Helm Values

```bash
# Save current values
helm get values airbyte -n airbyte > airbyte-current-values.yaml
```

## Uninstall

```bash
# Uninstall Airbyte
helm uninstall airbyte -n airbyte

# Delete namespace (will delete all PVCs)
kubectl delete namespace airbyte

# Delete S3 buckets (if needed)
aws s3 rb s3://hermes-data-sandbox-airbyte-logs --force
aws s3 rb s3://hermes-data-sandbox-airbyte-state --force
```

## Additional Resources

- [Airbyte Official Docs](https://docs.airbyte.com/)
- [Airbyte Helm Chart](https://github.com/airbytehq/airbyte-platform/tree/main/charts/airbyte)
- [Airbyte on Kubernetes](https://docs.airbyte.com/deploying-airbyte/on-kubernetes)
- [EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)

## Support

For issues:
1. Check [Airbyte Community Slack](https://airbyte.com/community)
2. Review [Airbyte GitHub Issues](https://github.com/airbytehq/airbyte/issues)
3. Consult team Kubernetes documentation
