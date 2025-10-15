# Example terraform.tfvars file for Spacelift wakanda stack

stack_name        = "wakanda-ctl-databricks-ctl-external-contractors"
stack_description = "Wakanda Databricks workspace infrastructure for ctl-databricks environment (Terraform-managed stack)"

repository   = "wakanda-data-pipeline"
branch       = "main"
project_root = "provisioning/workspaces/ctl-external-contractors" 

autodeploy        = false
terraform_version = "1.10.6"

labels = ["wakanda", "ctl-databricks", "databricks", "data-engineering"]

create_aws_integration = true
aws_role_arn           = "arn:aws:iam::135624721198:role/hermes-ctl-databricks-spacelift-deploy"

space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"
