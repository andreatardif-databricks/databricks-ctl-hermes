# This resource defines an AWS IAM role named "chimera-cross-account-access".
# The role's trust policy allows anyone in hermes to assume this role using the sts:AssumeRole action.

# This is used to grant cross-account or cross-service access to chimera db in other preprod & prod environments.
resource "aws_iam_role" "chimera_access_role" {
  name = "chimera-cross-account-access"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.account_id}:root"
        }
      }
    ]
  })
}