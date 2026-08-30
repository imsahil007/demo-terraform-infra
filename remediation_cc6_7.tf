# SOC2 CC6.7 remediation: Enforce HTTPS for client_upload bucket
resource "aws_s3_bucket_policy" "client_upload" {
  bucket = aws_s3_bucket.client_upload.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Deny",
        Principal = "*",
        Action = "s3:*",
        Resource = "${aws_s3_bucket.client_upload.arn}/*",
        Condition = {
          "Bool" = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}