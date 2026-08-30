# SOC2 CC6.3 remediation: Restricting bucket policy to specific principals
resource "aws_s3_bucket_policy" "client_upload" {
  bucket = aws_s3_bucket.client_upload.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = {
          AWS = "arn:aws:iam::123456789012:user/specific-user" # replace with actual trusted principal
        }
        Action    = [
          "s3:GetObject",
          "s3:PutObject"
        ]
        Resource  = "${aws_s3_bucket.client_upload.arn}/*"
        Condition = {
          "aws:RequestedRegion" = "us-west-2" # replace with actual region as applicable
        }
      }
    ]
  })
}