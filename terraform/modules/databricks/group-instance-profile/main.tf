/**
 * # Databricks Group Instance Profile Module
 *
 * Attaches an instance profile to a Databricks group, allowing all members
 * of the group to use the instance profile on clusters and pipelines.
 *
 * ## Usage
 * ```hcl
 * module "data_eng_redpanda" {
 *   source = "../../../modules/databricks/group-instance-profile"
 *
 *   group_id            = data.databricks_group.data_eng.id
 *   instance_profile_id = module.redpanda_instance_profile.instance_profile_arn
 * }
 * ```
 */

resource "databricks_group_instance_profile" "this" {
  group_id            = var.group_id
  instance_profile_id = var.instance_profile_id
}
