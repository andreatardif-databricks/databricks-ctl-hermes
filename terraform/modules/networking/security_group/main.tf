/**
 * # Security Group Module
 *
 * Generic security group module for creating AWS security groups with flexible ingress and egress rules.
 * Supports two modes:
 * 1. **Create mode** (default): Creates a new security group with the specified rules
 * 2. **Rules-only mode**: Adds rules to an existing security group (use `existing_security_group_id`)
 *
 * ## Usage - Create Mode
 *
 * ```hcl
 * module "lambda_sg" {
 *   source = "../../modules/networking/security_group"
 *
 *   project_name = "hermes"
 *   environment  = "production"
 *   name         = "lambda-function"
 *   description  = "Security group for Lambda function"
 *   vpc_id       = "vpc-12345678"
 *
 *   egress_rules = [
 *     {
 *       description     = "MySQL to RDS"
 *       from_port       = 3306
 *       to_port         = 3306
 *       protocol        = "tcp"
 *       security_groups = ["sg-rds123"]
 *       cidr_blocks     = []
 *     },
 *     {
 *       description     = "HTTPS for AWS APIs"
 *       from_port       = 443
 *       to_port         = 443
 *       protocol        = "tcp"
 *       security_groups = []
 *       cidr_blocks     = ["0.0.0.0/0"]
 *     }
 *   ]
 *
 *   common_tags = {
 *     ManagedBy = "terraform"
 *   }
 * }
 * ```
 *
 * ## Usage - Rules-Only Mode (for existing security groups)
 *
 * ```hcl
 * module "rds_ingress_rules" {
 *   source = "../../modules/networking/security_group"
 *
 *   # Use existing security group - no new SG will be created
 *   existing_security_group_id = "sg-28617741"
 *
 *   ingress_rules = [
 *     {
 *       description     = "MySQL from Lambda"
 *       from_port       = 3306
 *       to_port         = 3306
 *       protocol        = "tcp"
 *       security_groups = [module.lambda_sg.security_group_id]
 *     }
 *   ]
 * }
 * ```
 */

# ==============================================================================
# LOCAL VARIABLES
# ==============================================================================

locals {
  # Determine if we're in rules-only mode (existing SG) or create mode (new SG).
  # Use the explicit var.rules_only_mode when provided (required when
  # existing_security_group_id is a computed value not known at plan time).
  rules_only_mode   = var.rules_only_mode != null ? var.rules_only_mode : var.existing_security_group_id != null
  security_group_id = local.rules_only_mode ? var.existing_security_group_id : aws_security_group.this[0].id
}

# ==============================================================================
# SECURITY GROUP (only created if not using existing_security_group_id)
# ==============================================================================

resource "aws_security_group" "this" {
  count = local.rules_only_mode ? 0 : 1

  name_prefix = "${var.project_name}-${var.environment}-${var.name}-"
  description = var.description
  vpc_id      = var.vpc_id

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-${var.name}"
    Purpose = var.purpose
  })

  lifecycle {
    create_before_destroy = true
  }
}

# ==============================================================================
# INGRESS RULES
# ==============================================================================

resource "aws_security_group_rule" "ingress" {
  count = length(var.ingress_rules)

  type              = "ingress"
  security_group_id = local.security_group_id

  description = lookup(var.ingress_rules[count.index], "description", null)
  from_port   = var.ingress_rules[count.index].from_port
  to_port     = var.ingress_rules[count.index].to_port
  protocol    = var.ingress_rules[count.index].protocol

  # Support self-referencing, security group references, or CIDR blocks (mutually exclusive)
  self                     = lookup(var.ingress_rules[count.index], "self", false) ? true : null
  cidr_blocks              = lookup(var.ingress_rules[count.index], "self", false) ? null : (length(lookup(var.ingress_rules[count.index], "security_groups", [])) > 0 ? null : lookup(var.ingress_rules[count.index], "cidr_blocks", null))
  source_security_group_id = lookup(var.ingress_rules[count.index], "self", false) ? null : (length(lookup(var.ingress_rules[count.index], "security_groups", [])) > 0 ? var.ingress_rules[count.index].security_groups[0] : null)
}

# ==============================================================================
# EGRESS RULES
# ==============================================================================

resource "aws_security_group_rule" "egress" {
  count = length(var.egress_rules)

  type              = "egress"
  security_group_id = local.security_group_id

  description = lookup(var.egress_rules[count.index], "description", null)
  from_port   = var.egress_rules[count.index].from_port
  to_port     = var.egress_rules[count.index].to_port
  protocol    = var.egress_rules[count.index].protocol

  # Support self-referencing, security group references, or CIDR blocks (mutually exclusive)
  self                     = lookup(var.egress_rules[count.index], "self", false) ? true : null
  cidr_blocks              = lookup(var.egress_rules[count.index], "self", false) ? null : (length(lookup(var.egress_rules[count.index], "security_groups", [])) > 0 ? null : lookup(var.egress_rules[count.index], "cidr_blocks", null))
  source_security_group_id = lookup(var.egress_rules[count.index], "self", false) ? null : (length(lookup(var.egress_rules[count.index], "security_groups", [])) > 0 ? var.egress_rules[count.index].security_groups[0] : null)
}
