
# setup the IAM module
module "iam" {
  source = "../modules/iam"
  
  account_id = local.account_id
}