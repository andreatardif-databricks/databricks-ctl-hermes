/**
 * # Databricks Instance Profile Module
 *
 * Registers an existing IAM instance profile with Databricks and optionally
 * grants access to groups and service principals.
 *
 * ## Usage
 * ```hcl
 * module "redpanda_instance_profile" {
 *   source = "../../../modules/databricks/instance-profile"
 *
 *   instance_profile_arn = module.redpanda_iam_role.instance_profile_arn
 *
 *   group_ids = [
 *     data.databricks_group.data_eng.id
 *   ]
 *
 *   service_principal_ids = [
 *     module.github_actions_service_principal.service_principal_id,
 *     data.databricks_service_principal.run_as_sp.id
 *   ]
 * }
 * ```
 */

resource "databricks_instance_profile" "this" {
  instance_profile_arn     = var.instance_profile_arn
  is_meta_instance_profile = var.is_meta_instance_profile
}

resource "databricks_group_instance_profile" "this" {
  for_each = toset(var.group_ids)

  group_id            = each.value
  instance_profile_id = var.instance_profile_arn
}

resource "databricks_service_principal_role" "this" {
  for_each = toset(var.service_principal_ids)

  service_principal_id = each.value
  role                 = var.instance_profile_arn
}
