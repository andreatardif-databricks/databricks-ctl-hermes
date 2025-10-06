# Instructions to setup AWS CLI, Terraform and Terragrunt

In order to work with our IaC, you'll need to setup the Terraform and Terragrunt (and AWS CLI which they depend on). This file contains a comprehensive documentation with step by step instructions on how to install and configure each tool needed to deploy a Databricks resource in CTL environments.

## AWS CLI

1. You'll need [Homebrew](https://brew.sh/) installed
2. Install awscli: `brew install awscli`
    NOTE: there are 2 repos - [devops-cli](https://github.com/CrisisTextLine/devops-cli/tree/main?tab=readme-ov-file#user-guide) and the legacy [devops](https://github.com/CrisisTextLine/devops-cli/tree/main) which are used by other teams to login to AWS and other convenience scripts, but those repos are tightly coupled with CAT/DEVEX workflow and they don't work for data engineering for now (and they have many features we don't actually need as we're not Go developers). So we're still doing the simpler process of running aws cli commands.
3. Edit your AWS config file (create it, if you don't have one yet): `code ~/.aws/config`
   1. Replace all contents of your config with the contents of [this](config/aws_config) configuration template.
   2. Replace all occurrences of the placeholder (`<put your name here>`) with your name. This is only for cloudtrail purposes so there's no need to be your exact CTL username, most of us are using our first names (note that there's still other ways to track who performed certain actions, but this is meant to make any log traces easier).
4. In order to authenticate into AWS, you'll need the profile name for which you want to login in, so let's say you want to login into `ctl-databricks` account, and you have the following profiles:
    <p align="center" width="100%">
        <img width="25%" src="aws_access_portal.png" alt="AWS access portal"/>
    </p>

    1. Copy the role name you want to use, for example `sso-databricks-workspace-admin`
    2. Search, in your AWS config file, for the same `sso_role_name`, i.e., you'll find ⌘+F `sso-databricks-workspace-admin` and find the line `sso_role_name = sso-databricks-workspace-admin`.
    3. Copy the name of the respective profile, i.e., from the line right above which contains the profile name like `[profile ctl-databricks-workspace-admin]` you'll copy only the `ctl-databricks-workspace-admin` part.
    4. Then you'll need to set `AWS_PROFILE`: `export AWS_PROFILE=ctl-databricks-workspace-admin`
    5. And finally run `aws sso login`, which is going to open your browser to authenticate in AWS.
    <p align="center" width="100%">
        <img width="25%" src="ask-permission-aws-sso.png" alt="AWS asking permission for SSO login"/>
    </p>

    6. Click the "Allow access" button in the page that opens and after the page refreshes it will say when you can close the tab.
    <p align="center" width="100%">
        <img width="25%" src="approved-access-sso.png" alt="Success message for access approved"/>
    </p>

    7. Back to the terminal, you can test you have successfully authenticated by running a simple command like `aws s3 ls`.

## Deploying infrastructure changes

1. Install [OpenTofu](https://opentofu.org/docs/intro/install/homebrew/)
2. Install [Terragrunt](https://terragrunt.gruntwork.io/docs/getting-started/install/#install-via-a-package-manager)
3. Install [Terraform Docs](https://terraform-docs.io/user-guide/installation/#homebrew)
4. To deploy in `ctl-dev`, `ctl-prod`, `tai-prod`, and `ctl-datascience`, use this profile:
    `export AWS_PROFILE=ctl-databricks-workspace-admin`

-     `export AWS_PROFILE=ctl-databricks-workspace-admin`
-     `export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=ctl-databricks-workspace-admin`

    For other services like convo sim lambdas, use this:

-     `export AWS_PROFILE=ctl-databricks-dev-rw`
-     `export TF_AWS_DATABRICKS_WORKSPACE_PROFILE=ctl-databricks-dev-rw`

5. You can test if your setup is working by changing directory to `wakanda-data-pipeline/provisioning/workspaces/ctl-dev/user-base` and running `terragrunt plan`
    NOTE: you need to be logged in AWS CLI as described in the steps above.

## troubleshooting commands ##
Below are some commands for reference for when you get in trouble trying to deploy something.

### fresh cache so we trigger real provider startup
`rm -rf .terragrunt-cache .terraform .terraform.lock.hcl`

### give the provider handshake more time
`export TF_PLUGIN_CLIENT_TIMEOUT=3m`

### run apply with verbose logs

`TF_LOG=DEBUG terragrunt plan`

### clear caches and lockfiles
`find . -name "*.tfstate*" -delete && find . -name ".terraform.lock.hcl" -delete && find . -name ".terraform" -type d -exec rm -rf {} + 2>/dev/null || true`

### fix terraform formatting
`tofu fmt -recursive`
