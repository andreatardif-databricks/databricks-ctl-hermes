# EC2 Module Refactoring Assessment

**Date:** October 28, 2025  
**Branch:** refactor/ec2-module  
**Status:** Assessment Phase

## Executive Summary

The current EC2 module (`terraform/modules/compute/ec2`) is tightly coupled to JMeter load testing use cases with hardcoded dependencies and a fixed template structure. This assessment identifies key issues and proposes a refactoring approach to create a flexible, reusable EC2 module.

---

## Current State Analysis

### Module: `terraform/modules/compute/ec2`

#### Issues Identified

1. **Hardcoded JMeter Dependencies**
   - Module name references: `jmeter_ec2`, `jmeter` throughout resources
   - Security group specifically named for JMeter
   - IAM role and instance profile hardcoded with "jmeter" naming
   - Purpose tags locked to "jmeter-load-testing"

2. **Fixed Template Structure**
   - Single hardcoded template: `user_data.sh.tpl`
   - Template path is fixed in locals: `${path.module}/templates/user_data.sh.tpl`
   - No flexibility to use different templates or skip user_data
   - Template is 213 lines of JMeter-specific installation code

3. **RDS-Specific Coupling**
   - Multiple mandatory RDS-related variables:
     - `rds_security_group_id`
     - `rds_endpoint`
     - `rds_port`
     - `rds_database_name`
     - `rds_username`
   - Security group rule specifically for RDS ingress
   - Template variables focused on database connection strings

4. **Limited Reusability**
   - Cannot create multiple EC2 instances with different configurations
   - Cannot use for non-JMeter/non-database workloads
   - Outputs hardcode JMeter information
   - SSH and SSM commands reference specific profile names

5. **Inflexible Security Group**
   - Security group created within module (not optional)
   - Limited to SSH ingress only
   - Cannot add custom ingress/egress rules easily
   - RDS security group rule is conditional but still database-specific

### Module: `terraform/modules/compute/chimera-test-ec2`

This module demonstrates similar issues but with Chimera-specific dependencies:
- Hardcoded Chimera database configuration
- Cross-account role assumption logic
- Chimera-specific IAM policies
- Fixed user_data template for Chimera setup

**Key Insight:** The existence of `chimera-test-ec2` as a separate module confirms the current EC2 module is not reusable enough.

---

## Proposed Refactoring Strategy

### Design Principles

1. **Separation of Concerns**
   - Core EC2 infrastructure vs. application-specific setup
   - Network security vs. compute resources
   - IAM policies should be composable

2. **Configuration Over Hardcoding**
   - User data should be optional and configurable
   - Resource naming should be flexible
   - All dependencies should be optional

3. **Composition Over Duplication**
   - One flexible EC2 module instead of multiple specialized ones
   - Use variables to enable/disable features
   - Support multiple use cases through configuration

---

## Refactoring Plan

### Phase 1: Core Module Refactoring

#### 1.1 Generic Naming
**Current:**
```hcl
resource "aws_security_group" "jmeter_ec2" {
  name = "${var.project_name}-${var.environment}-jmeter-ec2"
}
```

**Proposed:**
```hcl
resource "aws_security_group" "ec2" {
  name = "${var.project_name}-${var.environment}-${var.instance_name}-ec2"
}
```

#### 1.2 Flexible User Data
**Current:**
```hcl
locals {
  user_data = templatefile("${path.module}/templates/user_data.sh.tpl", {
    # Fixed template with hardcoded path
  })
}
```

**Proposed:**
```hcl
locals {
  user_data = var.user_data_template_path != null ? (
    var.user_data_template_vars != null ? 
      templatefile(var.user_data_template_path, var.user_data_template_vars) :
      file(var.user_data_template_path)
  ) : var.user_data_base64 != null ? var.user_data_base64 : null
}
```

#### 1.3 Optional Security Group
**Proposed:**
- Add variable to use existing security group OR create new one
- Make security group rules configurable via variables
- Support multiple ingress/egress rules

#### 1.4 Optional Database Integration
**Proposed:**
- Move all RDS variables to optional object variable
- Only create RDS-related security group rules if database config provided
- Support multiple database types (PostgreSQL, MySQL, etc.)

#### 1.5 Flexible IAM Configuration
**Proposed:**
```hcl
variable "iam_policies" {
  description = "Map of IAM policies to attach to the EC2 role"
  type = map(object({
    policy_arn = optional(string)
    policy_json = optional(string)
  }))
  default = {}
}

variable "enable_ssm" {
  description = "Enable AWS Systems Manager access"
  type        = bool
  default     = true
}
```

### Phase 2: Variable Structure

#### New Variables to Add

```hcl
variable "instance_name" {
  description = "Name identifier for the EC2 instance (used in resource naming)"
  type        = string
}

variable "purpose" {
  description = "Purpose tag value for the instance"
  type        = string
  default     = "general-purpose"
}

variable "user_data_template_path" {
  description = "Path to user data template file (relative to root module or absolute)"
  type        = string
  default     = null
}

variable "user_data_template_vars" {
  description = "Variables to pass to user data template"
  type        = map(any)
  default     = null
}

variable "user_data_base64" {
  description = "Base64 encoded user data (alternative to template)"
  type        = string
  default     = null
}

variable "create_security_group" {
  description = "Whether to create a new security group"
  type        = bool
  default     = true
}

variable "security_group_ids" {
  description = "List of existing security group IDs (used when create_security_group is false)"
  type        = list(string)
  default     = []
}

variable "security_group_ingress_rules" {
  description = "List of ingress rules for the security group"
  type = list(object({
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = optional(list(string))
    source_security_group_id = optional(string)
    description = string
  }))
  default = []
}

variable "security_group_egress_rules" {
  description = "List of egress rules for the security group"
  type = list(object({
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = optional(list(string))
    destination_security_group_id = optional(string)
    description = string
  }))
  default = [{
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }]
}

variable "database_config" {
  description = "Optional database connection configuration"
  type = object({
    security_group_id = string
    endpoint          = string
    port              = number
    database_name     = string
    username          = string
  })
  default = null
}

variable "additional_iam_policies" {
  description = "Additional IAM policies to attach (policy ARNs)"
  type        = list(string)
  default     = []
}

variable "custom_iam_policy" {
  description = "Custom IAM policy document in JSON format"
  type        = string
  default     = null
}

variable "enable_ssm" {
  description = "Enable AWS Systems Manager (SSM) access"
  type        = bool
  default     = true
}

variable "enable_detailed_monitoring" {
  description = "Enable detailed CloudWatch monitoring"
  type        = bool
  default     = true
}

variable "associate_public_ip" {
  description = "Associate a public IP address with the instance"
  type        = bool
  default     = false
}

variable "ebs_optimized" {
  description = "Enable EBS optimization"
  type        = bool
  default     = true
}

variable "additional_tags" {
  description = "Additional tags specific to this instance"
  type        = map(string)
  default     = {}
}
```

#### Variables to Remove/Modify

- Remove: All `jmeter_*` variable names
- Remove: All hardcoded `rds_*` variables (replace with optional `database_config`)
- Modify: `allowed_ssh_cidr_blocks` → moved to `security_group_ingress_rules`

### Phase 3: Module Restructuring

#### Directory Structure

```
terraform/modules/compute/ec2/
├── main.tf                    # Core EC2 resources
├── security_groups.tf         # Security group logic (new)
├── iam.tf                     # IAM role and policies (new)
├── variables.tf               # All input variables
├── outputs.tf                 # All outputs
├── versions.tf                # Provider version constraints
├── locals.tf                  # Local computations (new)
├── examples/                  # Usage examples (new)
│   ├── basic/                 # Basic EC2 instance
│   ├── jmeter/               # JMeter load testing
│   │   ├── main.tf
│   │   └── user_data.sh.tpl
│   ├── chimera/              # Chimera database access
│   │   ├── main.tf
│   │   └── user_data.sh
│   └── web_server/           # Web server example
└── README.md                  # Comprehensive documentation
```

### Phase 4: Backward Compatibility

Create wrapper modules to maintain backward compatibility:

```
terraform/modules/compute/
├── ec2/                       # New flexible module
├── jmeter-ec2/               # Wrapper for JMeter (deprecated)
│   └── main.tf               # Calls ec2 module with JMeter config
└── chimera-test-ec2/         # Existing module (to be deprecated)
```

---

## Migration Strategy

### Step 1: Create Refactored Module (New)
- Implement new flexible EC2 module in parallel
- Don't modify existing module yet
- Test thoroughly with examples

### Step 2: Create Migration Wrappers
- Create backward-compatible wrapper modules
- These wrap the new module with old variable names
- Allows gradual migration

### Step 3: Update Documentation
- Create migration guide
- Document all new variables and patterns
- Provide example configurations for common use cases

### Step 4: Migrate Existing Usage
- Update `terraform/accounts/data-sandbox/main.tf`
- Test in sandbox environment
- Update other environments

### Step 5: Deprecate Old Modules
- Mark old module as deprecated
- Provide deprecation timeline
- Eventually remove after migration complete

---

## Benefits of Refactoring

1. **Reusability**
   - Single module for all EC2 use cases
   - No need to create specialized modules
   - Reduces code duplication

2. **Flexibility**
   - Support any workload type
   - Configurable security and IAM
   - Template or inline user data

3. **Maintainability**
   - One module to maintain
   - Clear separation of concerns
   - Better documentation

4. **Testability**
   - Easier to write tests
   - Example configurations serve as tests
   - Reduced complexity

5. **Scalability**
   - Can create multiple instances with different configs
   - Support for instance fleets
   - Better resource organization

---

## Example Usage Comparison

### Before (Current - JMeter Specific)

```hcl
module "jmeter_ec2" {
  source = "../../modules/compute/ec2"

  project_name = "data"
  environment  = "sandbox"
  
  vpc_id    = var.vpc_id
  subnet_id = var.subnet_id
  key_name  = var.key_name
  
  # Must provide all RDS variables even if not needed
  rds_security_group_id = var.aurora_sg_id
  rds_endpoint          = var.aurora_endpoint
  rds_port              = 5432
  rds_database_name     = "mydb"
  rds_username          = "admin"
}
```

### After (Proposed - Flexible)

#### Example 1: JMeter Load Testing
```hcl
module "jmeter_ec2" {
  source = "../../modules/compute/ec2"

  project_name  = "data"
  environment   = "sandbox"
  instance_name = "jmeter"
  purpose       = "load-testing"
  
  vpc_id    = var.vpc_id
  subnet_id = var.subnet_id
  key_name  = var.key_name
  
  user_data_template_path = "${path.module}/templates/jmeter_setup.sh.tpl"
  user_data_template_vars = {
    rds_endpoint = var.aurora_endpoint
    rds_port     = 5432
    rds_database = "mydb"
    rds_username = "admin"
  }
  
  database_config = {
    security_group_id = var.aurora_sg_id
    endpoint          = var.aurora_endpoint
    port              = 5432
    database_name     = "mydb"
    username          = "admin"
  }
  
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["10.0.0.0/8"]
      description = "SSH from corporate network"
    }
  ]
}
```

#### Example 2: Chimera Database Testing
```hcl
module "chimera_test_ec2" {
  source = "../../modules/compute/ec2"

  project_name  = "data"
  environment   = "sandbox"
  instance_name = "chimera-test"
  purpose       = "database-testing"
  
  vpc_id    = var.vpc_id
  subnet_id = var.private_subnet_id
  key_name  = var.key_name
  
  user_data_template_path = "${path.module}/templates/chimera_setup.sh"
  user_data_template_vars = {
    chimera_account_id  = var.chimera_account_id
    chimera_db_endpoint = var.chimera_db_endpoint
    chimera_db_name     = var.chimera_db_name
    cross_account_role  = var.cross_account_role_arn
  }
  
  custom_iam_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sts:AssumeRole"]
      Resource = var.cross_account_role_arn
    }]
  })
  
  additional_iam_policies = [
    "arn:aws:iam::aws:policy/AmazonRDSReadOnlyAccess"
  ]
}
```

#### Example 3: Simple Bastion Host (No User Data)
```hcl
module "bastion" {
  source = "../../modules/compute/ec2"

  project_name  = "data"
  environment   = "production"
  instance_name = "bastion"
  purpose       = "ssh-bastion"
  
  vpc_id              = var.vpc_id
  subnet_id           = var.public_subnet_id
  key_name            = var.key_name
  associate_public_ip = true
  
  instance_type = "t3.micro"
  
  security_group_ingress_rules = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = ["203.0.113.0/24"]
      description = "SSH from office IP"
    }
  ]
  
  enable_ssm = true
}
```

---

## Risk Assessment

### Low Risk
- Creating new module alongside existing one
- Backward-compatible wrappers
- Thorough testing in sandbox

### Medium Risk
- Migration of existing deployments
- Potential state file changes
- Learning curve for new variable structure

### Mitigation Strategies
1. Comprehensive testing in sandbox
2. Detailed migration documentation
3. Maintain old module during transition period
4. Create automated tests
5. Use Terraform plan carefully before apply

---

## Timeline Estimate

1. **Phase 1: Core Refactoring** - 2-3 days
   - Implement new module structure
   - Create flexible variables
   - Build core functionality

2. **Phase 2: Examples & Documentation** - 1-2 days
   - Create usage examples
   - Write comprehensive README
   - Document migration path

3. **Phase 3: Testing** - 1-2 days
   - Test all example configurations
   - Validate backward compatibility
   - Security review

4. **Phase 4: Migration** - 1-2 days
   - Update sandbox environment
   - Create migration guide
   - Support team with transition

**Total Estimated Time:** 5-9 days

---

## Next Steps

1. **Review & Approval**
   - Review this assessment with team
   - Get approval for refactoring approach
   - Prioritize which features to implement first

2. **Implementation**
   - Start with core module refactoring
   - Build examples incrementally
   - Test each feature thoroughly

3. **Documentation**
   - Create comprehensive module README
   - Write migration guide
   - Update architecture diagrams

4. **Migration**
   - Plan migration schedule
   - Update environments systematically
   - Monitor for issues

---

## Questions for Discussion

1. Should we support both the old and new modules simultaneously during transition?
2. What is the deprecation timeline for the old module?
3. Are there other EC2 use cases we should support in the refactored module?
4. Should we implement Auto Scaling Group support in the module?
5. Do we need support for multiple network interfaces?
6. Should we add CloudWatch alarms configuration?

---

## Conclusion

The current EC2 module requires significant refactoring to be truly reusable. The proposed approach maintains backward compatibility while providing the flexibility needed for multiple use cases. The refactoring will eliminate the need for separate specialized EC2 modules (like `chimera-test-ec2`) and reduce maintenance burden.

**Recommendation:** Proceed with refactoring using the phased approach outlined above.
