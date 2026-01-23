# KHP Cross-Account IAM Role Setup for CTL Lambda Access

## Overview

KHP needs to create an IAM role in their AWS account (580357164695) that allows CTL's Lambda function to assume it and upload CSV files to the S3 bucket `ctls3bucket`.

---

## CTL Lambda Role ARN (for reference)

```
arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda
```

---

## Step 1: Create IAM Role with Trust Policy

1. Sign in to the **AWS Console** in KHP's account (580357164695)
2. Navigate to **IAM** → **Roles** → **Create role**
3. Select **Custom trust policy**
4. Paste the following trust policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::347084598518:role/hermes-ca-primary-khp-webchat-export-lambda"
      },
      "Action": "sts:AssumeRole",
      "Condition": {
        "StringEquals": {
          "sts:ExternalId": "ctl-khp-webchat-export-2025"
        }
      }
    }
  ]
}
```

5. Click **Next**
6. **Skip** adding permissions policies (we'll add inline policy next)
7. Click **Next**
8. Enter Role name: `CTLWebchatExportAccess`
9. Enter Description: `Allows CTL Lambda to upload webchat export CSVs`
10. Click **Create role**

---

## Step 2: Add S3 Permissions Policy

1. In the IAM console, open the role **CTLWebchatExportAccess**
2. Go to the **Permissions** tab
3. Click **Add permissions** → **Create inline policy**
4. Click the **JSON** tab
5. Paste the following policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowS3Upload",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::ctls3bucket/ctl-webchat-2025-exports/*"
    }
  ]
}
```

6. Click **Next**
7. Enter Policy name: `S3WebchatExportUpload`
8. Click **Create policy**

---

## Step 3: Share Role ARN with CTL

1. In the IAM console, open the role **CTLWebchatExportAccess**
2. Copy the **ARN** at the top of the page

The ARN will be:
```
arn:aws:iam::580357164695:role/CTLWebchatExportAccess
```

3. **Share this ARN with CTL** via email or Slack

---

## Security Details

- **External ID**: `ctl-khp-webchat-export-2025` prevents unauthorized access
- **Permissions**: Role can only upload files to `ctls3bucket/ctl-webchat-2025-exports/*`
- **Trust**: Only CTL's specific Lambda role can assume this role
- **No Read Access**: Role cannot read, delete, or list S3 objects

---

## What Happens After Setup

1. CTL will update their Lambda to assume this role before uploading
2. CTL will test by invoking their Lambda function
3. CSV files will appear in `s3://ctls3bucket/ctl-webchat-2025-exports/`
4. Files will be named: `khp_webchat_export_2025_YYYYMMDD_HHMMSS.csv`

---

## Summary Checklist

- [ ] Create IAM role `CTLWebchatExportAccess` with trust policy
- [ ] Add inline policy `S3WebchatExportUpload` with S3 permissions
- [ ] Share role ARN `arn:aws:iam::580357164695:role/CTLWebchatExportAccess` with CTL
