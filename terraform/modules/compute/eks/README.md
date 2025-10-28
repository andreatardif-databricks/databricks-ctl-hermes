# EKS Module

Production-ready Amazon EKS (Elastic Kubernetes Service) cluster module with managed node groups, security best practices, and essential add-ons.

## Features

- **EKS Cluster**: Fully configured Kubernetes control plane
- **Managed Node Groups**: Auto-scaling worker nodes with customizable instance types
- **Security**:
  - KMS encryption for Kubernetes secrets
  - Security groups with least-privilege rules
  - IMDSv2 enforcement on nodes
  - Private API endpoint support
- **IAM Roles**:
  - Cluster role with necessary policies
  - Node role with ECR, CNI, and SSM access
  - OIDC provider for IRSA (IAM Roles for Service Accounts)
  - EBS CSI driver role for persistent volumes
- **Add-ons**:
  - VPC CNI (pod networking)
  - CoreDNS (service discovery)
  - kube-proxy (network proxy)
  - EBS CSI Driver (persistent storage)
- **Observability**: CloudWatch logging for control plane

## Usage

### Basic Example

```hcl
module "eks" {
  source = "../../modules/compute/eks"

  project_name = "hermes"
  environment  = "data-sandbox"

  # Networking
  vpc_id     = "vpc-12345678"
  subnet_ids = ["subnet-1234", "subnet-5678", "subnet-9012"]

  # Cluster configuration
  cluster_version = "1.30"

  common_tags = {
    Project     = "hermes"
    Environment = "data-sandbox"
    ManagedBy   = "terraform"
  }
}
```

### Advanced Example with Custom Node Groups

```hcl
module "eks" {
  source = "../../modules/compute/eks"

  project_name = "hermes"
  environment  = "production"

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnet_ids

  cluster_version = "1.30"

  # Multiple node groups for different workload types
  node_groups = {
    # General purpose workloads
    general = {
      desired_size   = 3
      min_size       = 2
      max_size       = 6
      instance_types = ["t3.large"]
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
      labels         = { workload = "general" }
      taints         = []
    }

    # Spot instances for batch/fault-tolerant workloads
    spot = {
      desired_size   = 2
      min_size       = 0
      max_size       = 10
      instance_types = ["t3.large", "t3a.large"]
      capacity_type  = "SPOT"
      disk_size      = 100
      labels         = { workload = "batch" }
      taints = [{
        key    = "spot"
        value  = "true"
        effect = "NoSchedule"
      }]
    }

    # Compute-optimized for data processing
    compute = {
      desired_size   = 2
      min_size       = 1
      max_size       = 5
      instance_types = ["c5.xlarge"]
      capacity_type  = "ON_DEMAND"
      disk_size      = 100
      labels         = { workload = "compute-intensive" }
      taints         = []
    }
  }

  # Security - restrict API access to corporate network
  cluster_endpoint_public_access_cidrs = ["203.0.113.0/24"]

  # Enable all add-ons
  enable_aws_ebs_csi_driver = true
  enable_vpc_cni             = true
  enable_coredns             = true
  enable_kube_proxy          = true

  common_tags = {
    Project     = "hermes"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}
```

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.6 |
| aws | >= 5.0 |
| tls | >= 4.0 |

## Inputs

### Required

| Name | Description | Type |
|------|-------------|------|
| project_name | Name of the project | `string` |
| environment | Environment name | `string` |
| vpc_id | VPC ID where EKS will be created | `string` |
| subnet_ids | List of subnet IDs (min 2 AZs) | `list(string)` |

### Optional - Cluster Configuration

| Name | Description | Type | Default |
|------|-------------|------|---------|
| cluster_version | Kubernetes version | `string` | `"1.30"` |
| cluster_endpoint_public_access | Enable public API endpoint | `bool` | `true` |
| cluster_endpoint_private_access | Enable private API endpoint | `bool` | `true` |
| cluster_endpoint_public_access_cidrs | CIDRs for public API access | `list(string)` | `["0.0.0.0/0"]` |
| enable_cluster_encryption | Enable KMS encryption | `bool` | `true` |
| cluster_enabled_log_types | Control plane log types | `list(string)` | `["api", "audit", ...]` |
| cluster_log_retention_days | Log retention in days | `number` | `30` |

### Optional - Node Groups

| Name | Description | Type | Default |
|------|-------------|------|---------|
| node_groups | Map of node group configurations | `map(object)` | See [variables.tf](variables.tf) |
| node_group_ami_type | AMI type for nodes | `string` | `"AL2_x86_64"` |

### Optional - Add-ons

| Name | Description | Type | Default |
|------|-------------|------|---------|
| enable_aws_ebs_csi_driver | Enable EBS CSI driver | `bool` | `true` |
| enable_vpc_cni | Enable VPC CNI | `bool` | `true` |
| enable_coredns | Enable CoreDNS | `bool` | `true` |
| enable_kube_proxy | Enable kube-proxy | `bool` | `true` |

## Outputs

### Cluster Information

| Name | Description |
|------|-------------|
| cluster_id | EKS cluster name |
| cluster_arn | EKS cluster ARN |
| cluster_endpoint | Kubernetes API endpoint |
| cluster_version | Kubernetes version |
| kubeconfig_command | Command to configure kubectl |

### Security

| Name | Description |
|------|-------------|
| cluster_security_group_id | Cluster security group ID |
| node_security_group_id | Node security group ID |
| cluster_oidc_issuer_url | OIDC issuer URL for IRSA |
| oidc_provider_arn | OIDC provider ARN |

### IAM

| Name | Description |
|------|-------------|
| cluster_iam_role_arn | Cluster IAM role ARN |
| node_iam_role_arn | Node IAM role ARN |
| ebs_csi_driver_iam_role_arn | EBS CSI driver IAM role ARN |

### Node Groups

| Name | Description |
|------|-------------|
| node_group_ids | Map of node group IDs |
| node_group_arns | Map of node group ARNs |
| node_group_status | Map of node group statuses |

## Post-Deployment Steps

### 1. Configure kubectl

```bash
# Update your local kubeconfig
aws eks update-kubeconfig --region us-east-1 --name hermes-data-sandbox-eks

# Verify connection
kubectl get nodes
kubectl get pods -A
```

### 2. Verify Add-ons

```bash
# Check EKS add-ons
aws eks list-addons --cluster-name hermes-data-sandbox-eks

# Check add-on versions
kubectl get daemonset -n kube-system
```

### 3. Deploy Sample Application

```bash
# Create a test deployment
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=LoadBalancer

# Check status
kubectl get svc nginx
```

## Security Best Practices

1. **Private Endpoints**: For production, set `cluster_endpoint_public_access = false`
2. **CIDR Restrictions**: Limit `cluster_endpoint_public_access_cidrs` to known IPs
3. **Encryption**: KMS encryption is enabled by default
4. **IMDSv2**: Enforced on all nodes via launch template
5. **Audit Logging**: All control plane logs enabled by default
6. **IRSA**: Use IAM Roles for Service Accounts instead of node roles

## Cost Optimization

- **Spot Instances**: Use `capacity_type = "SPOT"` for fault-tolerant workloads
- **Right-sizing**: Start with smaller instance types and scale up as needed
- **Auto-scaling**: Node groups support cluster autoscaler
- **Fargate**: Consider Fargate for serverless workloads (not included in this module)

## Troubleshooting

### Nodes not joining cluster

```bash
# Check node status
kubectl get nodes

# Check CloudWatch logs for node issues
aws logs tail /aws/eks/hermes-data-sandbox-eks/cluster --follow
```

### Add-on issues

```bash
# Describe add-on
aws eks describe-addon --cluster-name hermes-data-sandbox-eks --addon-name vpc-cni

# Check add-on pods
kubectl get pods -n kube-system
kubectl logs -n kube-system <pod-name>
```

## References

- [EKS Best Practices Guide](https://aws.github.io/aws-eks-best-practices/)
- [EKS User Guide](https://docs.aws.amazon.com/eks/latest/userguide/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [EBS CSI Driver](https://github.com/kubernetes-sigs/aws-ebs-csi-driver)

## Module Maintenance

- **Terraform Version**: Keep aligned with project standards
- **Kubernetes Version**: Update quarterly to stay within AWS support window
- **Add-on Versions**: Auto-updated to latest compatible version
- **Security Patches**: Review AWS security bulletins monthly
