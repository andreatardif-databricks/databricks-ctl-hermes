# -------------------------------------------------------
# Cluster Policy
# Enforces guardrails on cluster configuration for all
# users assigned to this policy.
#
# Tag requirements (will reject any cluster create/edit that omits the tag or supplies a value outside the list):
#   - 'team'       : required, validated against allowlist
#   - 'affiliate'  : required, validated against allowlist
#   - 'env'        : required, validated against allowlist
#   - 'product'    : required, validated against allowlist
#   - 'managed-by' : fixed to "databricks"
# -------------------------------------------------------

resource "databricks_cluster_policy" "tagged" {
  name = "tagged-clusters-policy"

  definition = jsonencode({
    "custom_tags.team" = {
      type   = "allowlist" # makes the tag both required and constrained
      values = var.allowed_teams
    }
    "custom_tags.affiliate" = {
      type   = "allowlist"
      values = var.allowed_affiliates
    }
    "custom_tags.env" = {
      type   = "allowlist"
      values = var.allowed_envs
    }
    "custom_tags.product" = {
      type   = "allowlist"
      values = var.allowed_products
    }
    "custom_tags.managed-by" = {
      type   = "fixed" # makes the tag required and fixed to 'databricks'
      value  = "databricks"
      hidden = true # makes it invisible in the cluster UI so users can't attempt to override
    }
  })
}
