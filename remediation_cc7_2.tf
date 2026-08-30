# SOC2 CC7.2 remediation: Add GuardDuty detector and CloudWatch alarms for anomaly detection
resource "aws_guardduty_detector" "main" {
  enable = true
}

resource "aws_cloudwatch_metric_alarm" "unauthorized_api_calls" {
  alarm_name                = "UnauthorizedAPICalls"
  metric_name               = "UnauthorizedAPI"
  namespace                 = "AWS/ApiGateway"
  statistic                 = "Sum"
  period                    = 300
  evaluation_periods        = 1
  threshold                 = 1
  comparison_operator       = "GreaterThanThreshold"
  alarm_description         = "Alarm for unauthorized API calls"
  alarm_actions             = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "root_account_usage" {
  alarm_name                = "RootAccountUsage"
  metric_name               = "RootAccountUsage"
  namespace                 = "AWS/CloudTrail"
  statistic                 = "Sum"
  period                    = 300
  evaluation_periods        = 1
  threshold                 = 1
  comparison_operator       = "GreaterThanThreshold"
  alarm_description         = "Alarm for root account usage"
  alarm_actions             = [aws_sns_topic.alerts.arn]
}

resource "aws_sns_topic" "alerts" {
  name = "security_alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = "security-alerts@example.com"
}