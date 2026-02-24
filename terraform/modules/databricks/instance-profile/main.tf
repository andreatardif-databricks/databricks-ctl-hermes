/**
 * # Databricks Instance Profile Module
 *
 * Registers an existing IAM instance profile with Databricks so it can be
 * selected in cluster/pipeline configurations under Admin Settings > Instance Profiles.
 *
 * ## Usage
 * ```hcl
 * module "redpanda_databricks_instance_profile" {
 *   source = "../../../modules/databricks/instance-profile"
 *
 *   instance_profile_arn = module.iam_role.instance_profile_arn
 * }
 * ```
 */

resource "databricks_instance_profile" "this" {
  instance_profile_arn     = var.instance_profile_arn
  is_meta_instance_profile = var.is_meta_instance_profile
}
