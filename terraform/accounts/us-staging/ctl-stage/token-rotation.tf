# terraform/accounts/us-staging/ctl-stage/token-rotation.tf
# Standalone workspace automation token with automated 30-day rotation.
#
# Decoupled from the workspace resource so the token can be rotated without
# recreating the workspace. On each terraform apply after the 30-day window,
# time_rotating.workspace_token is refreshed, which triggers replacement of
# databricks_token.workspace_automation, which updates Secrets Manager.
#
# To rotate immediately: terraform taint time_rotating.workspace_token

# ==============================================================================
# ROTATION SCHEDULE
# ==============================================================================

resource "time_rotating" "workspace_token" {
  rotation_days = 30
}

# ==============================================================================
# WORKSPACE AUTOMATION TOKEN
# ==============================================================================

resource "databricks_token" "workspace_automation" {
  provider = databricks.workspace
  comment  = "Terraform workspace automation token (rotates every 30 days)"

  # 35-day lifetime gives a safety buffer over the 30-day rotation schedule,
  # preventing token expiry if an apply is delayed by a few days.
  lifetime_seconds = 86400 * 35

  lifecycle {
    # Force token replacement whenever the rotation window ticks over.
    replace_triggered_by = [time_rotating.workspace_token.rotation_rfc3339]
  }

  depends_on = [databricks_mws_workspaces.this]
}
