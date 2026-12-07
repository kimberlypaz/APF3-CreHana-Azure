output "vpc_id" {
  value = aws_vpc.main.id
}
output "public_subnets" {
  value = aws_subnet.public[*].id
}
output "private_subnets" {
  value = aws_subnet.private[*].id
}
output "app_instance_id" {
  value = aws_instance.app.id
}
output "app_private_ip" {
  value = aws_instance.app.private_ip
}
output "bucket_name" {
  value = aws_s3_bucket.videos.bucket
}
output "demo_url" {
  value = "http://${aws_lb.app.dns_name}"
}
output "alb_arn_suffix" {
  value = aws_lb.app.arn_suffix
}

output "autoscaling_group_name" {
  value = aws_autoscaling_group.app.name
}

output "cloudwatch_dashboard_name" {
  value = aws_cloudwatch_dashboard.app.dashboard_name
}

output "alert_topic_arn" {
  value = aws_sns_topic.alerts.arn
}
