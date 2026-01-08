# KHP S3 Bucket Policy for CTL Access

## Overview

This document contains the S3 bucket policy that **Kids Help Phone (KHP)** must add to their bucket `580357164695-ctls3bucket` to allow Crisis Text Line's Lambda function to upload CSV files.

---

## Background

CTL's KHP Webchat Export Lambda (`hermes-ca-primary-khp-webchat-export`) runs in the **ca-primary account (347084598518)** and needs to write CSV files directly to KHP's S3 bucket in their AWS account (**580357164695**).

Previously, this integration used S3 Access Points, but access point authentication failed with `403 AccessDenied` errors. The solution is to switch to direct S3 bucket access with cross-account permissions granted via bucket policy.

---

## Required Bucket Policy

KHP must add the following policy to their S3 bucket **`580357164695-ctls3bucket`**:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCTLLambdaUpload",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda"
      },
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::580357164695-ctls3bucket/ctl-webchat-2025-exports/*"
    }
  ]
}
```

---

## How to Apply the Bucket Policy

### Via AWS Console

1. Sign in to the AWS Console in KHP's account (580357164695)
2. Navigate to **S3** → **Buckets** → **`580357164695-ctls3bucket`**
3. Click the **Permissions** tab
4. Scroll to **Bucket policy** and click **Edit**
5. Paste the JSON policy above
6. Click **Save changes**

### Via AWS CLI

```bash
# Save the policy to a file
cat > bucket-policy.json << 'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCTLLambdaUpload",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda"
      },
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::580357164695-ctls3bucket/ctl-webchat-2025-exports/*"
    }
  ]
}
EOF

# Apply the policy
aws s3api put-bucket-policy \
  --bucket 580357164695-ctls3bucket \
  --policy file://bucket-policy.json \
  --profile khp-production
```

### Via Terraform (if KHP uses IaC)

```hcl
resource "aws_s3_bucket_policy" "ctl_access" {
  bucket = "580357164695-ctls3bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCTLLambdaUpload"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda"
        }
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl"
        ]
        Resource = "arn:aws:s3:::580357164695-ctls3bucket/ctl-webchat-2025-exports/*"
      }
    ]
  })
}
```

---

## Policy Explanation

| Element | Value | Purpose |
|---------|-------|---------|
| **Principal** | `arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda` | CTL's Lambda execution role |
| **Action** | `s3:PutObject`, `s3:PutObjectAcl` | Allows file upload and ACL setting |
| **Resource** | `arn:aws:s3:::580357164695-ctls3bucket/ctl-webchat-2025-exports/*` | Restricts access to the export prefix only |

---

## Security Considerations

1. **Least Privilege** - The policy only grants `PutObject` permissions, not `GetObject`, `DeleteObject`, or `ListBucket`
2. **Prefix Restriction** - Access is limited to `ctl-webchat-2025-exports/*`, preventing writes to other paths
3. **Single Role** - Only CTL's specific Lambda role can upload, not the entire CTL account
4. **No Public Access** - This is a private cross-account policy; the bucket remains private

---

## Testing the Policy

After KHP applies the policy, CTL can test cross-account access by invoking the Lambda:

```bash
aws lambda invoke \
  --function-name hermes-ca-primary-khp-webchat-export \
  --region ca-central-1 \
  --profile ca-primary \
  response.json

cat response.json
```

Expected success output:
```json
{
  "statusCode": 200,
  "body": "{\"message\":\"KHP Webchat Export completed\",\"version\":\"1.0.0\",\"status\":\"success\",\"rows_exported\":100667,\"s3_location\":\"s3://580357164695-ctls3bucket/ctl-webchat-2025-exports/khp_webchat_export_2025_20260108_172321.csv\"}"
}
```

---

## Troubleshooting

### Error: "Access Denied" after applying policy

- **Verify bucket name** - Ensure `580357164695-ctls3bucket` is correct
- **Check role ARN** - Confirm Lambda role ARN matches exactly
- **Wait for propagation** - S3 bucket policies can take a few seconds to apply

### Error: "No such bucket"

- Confirm the bucket exists in KHP's account (580357164695)
- Verify the bucket is in `ca-central-1` region

---

## Contact

For questions or issues with this policy, contact:
- **CTL Team**: Platform/Data Engineering
- **KHP Team**: Infrastructure/DevOps

---

## Change History

| Date | Change | Author |
|------|--------|--------|
| 2026-01-08 | Initial policy created for direct bucket access (replaced access point) | CTL Platform Team |
