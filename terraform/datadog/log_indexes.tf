# terraform/datadog/log_indexes.tf
#
# Dedicated log indexes for routing and retention control.

# Routes all logs with source:databricks to a dedicated index.
# This allows separate retention policies and access control.
resource "datadog_logs_index" "databricks" {
  name = "databricks-logs"

  filter {
    query = "source:databricks"
  }

  # Uses account default retention (contract-specific)
}
