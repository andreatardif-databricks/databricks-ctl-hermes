# terraform/accounts/modules/storage/main.tf
# S3 storage module for Estuary data

# S3 bucket for Estuary data storage
resource "aws_s3_bucket" "estuary_data_storage" {
  bucket = "${var.project_name}-${var.environment}-estuary-data"

  tags = merge(var.common_tags, {
    Name    = "Estuary Data Storage"
    Purpose = "estuary-data-storage"
  })
}

resource "aws_s3_bucket_versioning" "estuary_data_storage" {
  bucket = aws_s3_bucket.estuary_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "estuary_data_storage" {
  bucket = aws_s3_bucket.estuary_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "estuary_data_storage" {
  bucket = aws_s3_bucket.estuary_data_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 bucket policy for Estuary data-plane access
resource "aws_s3_bucket_policy" "estuary_data_storage" {
  bucket = aws_s3_bucket.estuary_data_storage.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowUsersToAccessObjectsUnderPrefix"
        Effect = "Allow"
        Principal = {
          AWS = [
            var.estuary_data_plane_user_arn,
            var.estuary_flow_user_arn
          ]
        }
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.estuary_data_storage.arn}/*"
      },
      {
        Effect = "Allow"
        Principal = {
          AWS = [
            var.estuary_data_plane_user_arn,
            var.estuary_flow_user_arn
          ]
        }
        Action   = "s3:ListBucket"
        Resource = aws_s3_bucket.estuary_data_storage.arn
      },
      {
        Effect = "Allow"
        Principal = {
          AWS = [
            var.estuary_data_plane_user_arn,
            var.estuary_flow_user_arn
          ]
        }
        Action   = "s3:GetBucketPolicy"
        Resource = aws_s3_bucket.estuary_data_storage.arn
      }
    ]
  })
}
