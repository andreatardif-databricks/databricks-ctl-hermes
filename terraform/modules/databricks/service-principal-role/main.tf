/**
 * # Databricks Service Principal Role Module
 *
 * Attaches a role or instance profile to a Databricks service principal.
 *
 * ## Usage
 * ```hcl
 * module "run_as_sp_redpanda" {
 *   source = "../../../modules/databricks/service-principal-role"
 *
 *   service_principal_id = data.databricks_service_principal.run_as_sp.id
 *   role                 = module.redpanda_instance_profile.instance_profile_arn
 * }
 * ```
 */

resource "databricks_service_principal_role" "this" {
  service_principal_id = var.service_principal_id
  role                 = var.role
}
