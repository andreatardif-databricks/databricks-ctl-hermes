# ==============================================================================
# DATABRICKS WORKSPACE TOKEN MODULE
# ==============================================================================
# Creates a Databricks PAT with automated rotation via time_rotating.
#
# The workspace_url variable establishes an implicit graph dependency on the
# workspace resource, ensuring the token is not created before the workspace
# is ready. Token replacement is triggered automatically after rotation_days
# have elapsed.
#
# To rotate immediately: terraform taint module.<name>.time_rotating.this

resource "time_rotating" "this" {
  rotation_days = var.rotation_days
}

resource "databricks_token" "this" {
  # workspace_url is included in the comment to establish an implicit dependency
  # on the workspace resource and to identify the token's target workspace.
  comment          = "${var.comment} (${var.workspace_url})"
  lifetime_seconds = var.lifetime_days * 86400

  lifecycle {
    # Force token replacement whenever the rotation window ticks over.
    replace_triggered_by = [time_rotating.this.rotation_rfc3339]
  }
}
