# SOC2 CC7.1 remediation: Enable multi-region and log file validation for CloudTrail
resource "aws_cloudtrail" "main" {
  is_multi_region_trail       = true
  enable_log_file_validation   = true
}