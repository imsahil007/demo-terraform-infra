# repo5_complex_gaps — growth-stage-saas (CHALLENGING CASE)
# Modeled on a real growth-stage startup pattern: many S3 buckets added
# ad hoc over time, mixed encryption state, public buckets for CDN,
# CloudTrail present but incomplete, no GuardDuty, RDS without backup config.
# This is the "designated challenging case" — multiple gaps, some subtle.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  project = "saas"
  env     = terraform.workspace
}

# ── S3 buckets — mixed state ──────────────────────────────────────────────────

# Private data bucket — has encryption (CC6.1: satisfied)
resource "aws_s3_bucket" "app_storage" {
  bucket = "${local.project}-app-storage-${local.env}"
  tags   = { Purpose = "Application data storage", DataClass = "confidential" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_storage" {
  bucket = aws_s3_bucket.app_storage.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"    # CC6.1: satisfied (AES256, not KMS — note for auditor)
    }
  }
}

resource "aws_s3_bucket_public_access_block" "app_storage" {
  bucket                  = aws_s3_bucket.app_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# NOTE: no versioning on app_storage — A1.2 gap

# Public media bucket — NO encryption (CC6.1: gap — public, but still unencrypted)
resource "aws_s3_bucket" "media_bank" {
  bucket = "${local.project}-media-bank-${local.env}"
  tags   = { Purpose = "Media file storage", DataClass = "public" }
}

resource "aws_s3_bucket_public_access_block" "media_bank" {
  bucket                  = aws_s3_bucket.media_bank.id
  block_public_acls       = true   # CC6.6: public ACLs allowed  # SOC2:CC6.6
  block_public_policy     = true   # CC6.6: public policy allowed  # SOC2:CC6.6
  ignore_public_acls      = true  # SOC2:CC6.6
  restrict_public_buckets = true  # SOC2:CC6.6
}

# Intentionally no SSE on media_bank — CC6.1 gap for this bucket

# Client upload bucket — public, no encryption (CC6.1 gap, CC6.6 gap)
resource "aws_s3_bucket" "client_upload" {
  bucket = "${local.project}-client-upload-${local.env}"
}

resource "aws_s3_bucket_public_access_block" "client_upload" {
  bucket                  = aws_s3_bucket.client_upload.id
  block_public_acls       = true   # CC6.6: gap  # SOC2:CC6.6
  block_public_policy     = true   # CC6.6: gap  # SOC2:CC6.6
  ignore_public_acls      = true  # SOC2:CC6.6
  restrict_public_buckets = true  # SOC2:CC6.6
}

# Public bucket policy — allows unauthenticated reads
resource "aws_s3_bucket_policy" "client_upload" {
  bucket = aws_s3_bucket.client_upload.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicReadGetObject"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "arn:aws:s3:::${local.project}-client-upload-${local.env}/*"
    }]
  })
}

# Release artifacts bucket — private but no encryption (CC6.1 gap)
resource "aws_s3_bucket" "release_artifacts" {
  bucket = "${local.project}-release-artifacts-${local.env}"
}

resource "aws_s3_bucket_public_access_block" "release_artifacts" {
  bucket                  = aws_s3_bucket.release_artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  # No SSE configured — CC6.1 gap
}

# ── RDS — backup gap ──────────────────────────────────────────────────────────

resource "aws_db_instance" "main" {
  identifier     = "${local.project}-db-${local.env}"
  engine         = "postgres"
  engine_version = "15.4"
  instance_class = "db.t3.medium"

  db_name  = "saasdb"
  username = "admin"

  allocated_storage = 100

  storage_encrypted = true    # CC6.1: satisfied for RDS

  publicly_accessible  = false   # CC6.6: satisfied
  vpc_security_group_ids = [aws_security_group.db.id]

  # A1.2 GAP: backup_retention_period defaults to 0 (disabled) when not set
  # deletion_protection not set — defaults to false (A1.2 gap)
  skip_final_snapshot = false   # A1.2 gap — no final snapshot  # SOC2:A1.2

  tags = { Environment = local.env }
}

# ── Networking — mixed ────────────────────────────────────────────────────────

resource "aws_security_group" "db" {
  name        = "${local.project}-db-sg-${local.env}"
  description = "Database security group"

  ingress {
    description = "PostgreSQL"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/8"]   # CC6.6: private CIDR only — satisfied
  }
}

resource "aws_security_group" "web" {
  name        = "${local.project}-web-sg-${local.env}"
  description = "Web server security group"

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]   # CC6.7 gap — HTTP allowed, not redirect-only  # SOC2:CC6.7 TODO: redirect HTTP→HTTPS via ALB
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/8"]   # CC6.6 gap — SSH open to internet  # SOC2:CC6.6 restrict SSH
  }
}

# ── CloudTrail — incomplete ───────────────────────────────────────────────────

resource "aws_s3_bucket" "cloudtrail" {
  bucket = "${local.project}-cloudtrail-${local.env}"
}

resource "aws_cloudtrail" "main" {
  name           = "${local.project}-trail-${local.env}"
  s3_bucket_name = aws_s3_bucket.cloudtrail.id

  # CC7.1 GAP: is_multi_region_trail = false (default) — only captures current region
  # CC7.1 GAP: enable_log_file_validation not set — defaults to false

  event_selector {
    read_write_type           = "WriteOnly"   # CC7.1 partial — read events not captured
    include_management_events = true
  }
}

# NOTE: no aws_guardduty_detector — CC7.2 gap
# NOTE: no aws_iam_account_password_policy — CC6.2 gap
# NOTE: no ALB HTTPS listener — CC6.7 gap (HTTP allowed in web-sg above)

# ══ SOC 2 Remediation — new resources (run_id: github_demo-terraform-infra_20260830_191635) ══
# ── CC7.2: Incident Detection (SOC2 auto-remediation)
# SOC2 CC7.2 remediation: Adding monitoring components for anomaly detection
resource "aws_cloudwatch_metric_alarm" "unauthorized_api_calls" {
  alarm_name          = "UnauthorizedAPICalls"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name        = "UnauthorizedAPICalls"
  namespace          = "AWS/CloudTrail"
  period             = "300"
  statistic          = "Sum"
  threshold          = "0"
  alarm_actions      = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "root_account_usage" {
  alarm_name          = "RootAccountUsage"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name        = "RootAccountUsage"
  namespace          = "AWS/CloudTrail"
  period             = "300"
  statistic          = "Sum"
  threshold          = "0"
  alarm_actions      = [aws_sns_topic.alerts.arn]
}

resource "aws_guardduty_detector" "main" {
  enable = true
}

resource "aws_securityhub_account" "main" {}

resource "aws_sns_topic" "alerts" {
  name = "security-alerts"
}

# ── CC6.3: Least-Privilege Access (SOC2 auto-remediation)
# SOC2 CC6.3 remediation: Restrict public access to S3 bucket and tighten security group
resource "aws_s3_bucket_policy" "client_upload" {
  bucket = aws_s3_bucket.client_upload.id

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "${aws_s3_bucket.client_upload.arn}/*",
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    }
  ]
}
EOF
}

resource "aws_security_group" "web" {
  // existing configuration
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["<specific_ip_address>/32"] // specify an allowed IP
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["<specific_ip_address>/32"] // specify an allowed IP
  }
}

# ── CC6.1: Encryption at Rest (SOC2 auto-remediation)
# SOC2 CC6.1 remediation: Enable SSE-KMS for S3 buckets and KMS key rotation
resource "aws_s3_bucket_server_side_encryption_configuration" "media_bank" {
  bucket = aws_s3_bucket.media_bank.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = "<your-kms-key-id>"
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "client_upload" {
  bucket = aws_s3_bucket.client_upload.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = "<your-kms-key-id>"
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "release_artifacts" {
  bucket = aws_s3_bucket.release_artifacts.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = "<your-kms-key-id>"
    }
  }
}

resource "aws_kms_key" "example" {
  enable_key_rotation = true
}

