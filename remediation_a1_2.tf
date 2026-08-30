# SOC2 A1.2 remediation: Enable backups and versioning for recovery
resource "aws_db_instance" "main" {
  backup_retention_period = 7
  deletion_protection     = true
}

resource "aws_backup_plan" "main" {
  name = "daily-backup-plan"

  rule {
    rule_name         = "daily-backup-rule"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(0 2 * * ? *)"
    lifecycle {
      delete_after = 30
    }
  }
}

resource "aws_backup_vault" "main" {
  name = "main-backup-vault"
}

resource "aws_backup_selection" "main" {
  name          = "example-backup-selection"
  backup_plan_id = aws_backup_plan.main.id

  resources = [
    aws_db_instance.main.arn,
  ]
}

resource "aws_s3_bucket_versioning" "app_storage" {
  bucket = aws_s3_bucket.app_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "media_bank" {
  bucket = aws_s3_bucket.media_bank.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "client_upload" {
  bucket = aws_s3_bucket.client_upload.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "release_artifacts" {
  bucket = aws_s3_bucket.release_artifacts.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  versioning_configuration {
    status = "Enabled"
  }
}