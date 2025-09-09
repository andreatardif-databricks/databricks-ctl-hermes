locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
  
  # Derived values
  account_alias = {
    "851725615284" = "data-sandbox"
    "135624721198" = "ctl-databricks"
  }
  
  current_account_alias = local.account_alias[local.account_id]
}