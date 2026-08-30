# SOC2 CC6.1 remediation: Enable KMS encryption for S3 and RDS
resource "aws_kms_key" "app_key" {
  enable_key_rotation = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_storage" {
  bucket = aws_s3_bucket.app_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.app_key.id
    }
  }
}

resource "aws_db_instance" "main" {
  storage_encrypted = true
  kms_key_id       = aws_kms_key.app_key.id
}