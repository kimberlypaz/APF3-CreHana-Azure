resource "aws_cloudwatch_log_group" "containers" {
  name              = "/crehana-media/containers"
  retention_in_days = 7
}

resource "aws_iam_role_policy" "cloudwatch_agent" {
  name = "${var.project_name}-cloudwatch-agent"
  role = aws_iam_role.ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = ["cloudwatch:PutMetricData"]
        Resource  = "*"
        Condition = { StringEquals = { "cloudwatch:namespace" = "CWAgent" } }
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:DescribeLogStreams", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.containers.arn}:*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_launch_template" "app_scaling" {
  name_prefix            = "${var.project_name}-scale-"
  image_id               = data.aws_ami.al2023.id
  instance_type          = "t3.small"
  update_default_version = true

  vpc_security_group_ids = [aws_security_group.app.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }

  monitoring {
    enabled = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/user_data.sh.tftpl", {
    region = var.region, bucket = aws_s3_bucket.videos.bucket, db_password = var.db_password
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name    = "${var.project_name}-autoscaled"
      Project = var.project_name
    }
  }

  depends_on = [aws_cloudwatch_log_group.containers]
}

resource "aws_autoscaling_group" "app" {
  name                      = "${var.project_name}-asg"
  min_size                  = 1
  desired_capacity          = 1
  max_size                  = 2
  health_check_type         = "ELB"
  health_check_grace_period = 300
  default_instance_warmup   = 300
  vpc_zone_identifier       = aws_subnet.private[*].id
  target_group_arns         = [aws_lb_target_group.app.arn]
  metrics_granularity       = "1Minute"
  enabled_metrics = [
    "GroupMinSize", "GroupMaxSize", "GroupDesiredCapacity", "GroupInServiceInstances",
    "GroupPendingInstances", "GroupTerminatingInstances", "GroupTotalInstances"
  ]

  launch_template {
    id      = aws_launch_template.app_scaling.id
    version = aws_launch_template.app_scaling.latest_version
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-asg"
    propagate_at_launch = false
  }

  tag {
    key                 = "Project"
    value               = var.project_name
    propagate_at_launch = true
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  depends_on = [aws_iam_role_policy.cloudwatch_agent, aws_iam_role_policy_attachment.ssm_core]
}

resource "aws_autoscaling_policy" "cpu_target" {
  name                      = "${var.project_name}-cpu-target-45"
  autoscaling_group_name    = aws_autoscaling_group.app.name
  policy_type               = "TargetTrackingScaling"
  estimated_instance_warmup = 300

  target_tracking_configuration {
    target_value = 45
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
  }
}

resource "aws_sns_topic" "alerts" {
  name = "${var.project_name}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_log_metric_filter" "jobs_processed" {
  name           = "${var.project_name}-jobs-processed"
  log_group_name = aws_cloudwatch_log_group.containers.name
  pattern        = "processed"

  metric_transformation {
    name      = "JobsProcessed"
    namespace = "Crehana/MediaProcessing"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "jobs_failed" {
  name           = "${var.project_name}-jobs-failed"
  log_group_name = aws_cloudwatch_log_group.containers.name
  pattern        = "failed"

  metric_transformation {
    name      = "JobsFailed"
    namespace = "Crehana/MediaProcessing"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "jobs_failed" {
  alarm_name          = "${var.project_name}-job-failed"
  alarm_description   = "Notifica cuando un trabajo de video termina en estado failed."
  namespace           = "Crehana/MediaProcessing"
  metric_name         = "JobsFailed"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_dashboard" "app" {
  dashboard_name = "${var.project_name}-apf3"

  dashboard_body = jsonencode({
    start          = "-PT3H"
    periodOverride = "inherit"
    widgets = [
      {
        type       = "alarm", x = 0, y = 0, width = 24, height = 3
        properties = { alarms = [aws_cloudwatch_metric_alarm.jobs_failed.arn], title = "Alertas de procesamiento" }
      },
      {
        type = "metric", x = 0, y = 3, width = 12, height = 6
        properties = {
          region = var.region, title = "Capacidad del Auto Scaling Group", view = "timeSeries", stat = "Average", period = 60
          metrics = [
            ["AWS/AutoScaling", "GroupDesiredCapacity", "AutoScalingGroupName", aws_autoscaling_group.app.name],
            ["AWS/AutoScaling", "GroupInServiceInstances", "AutoScalingGroupName", aws_autoscaling_group.app.name],
            ["AWS/AutoScaling", "GroupPendingInstances", "AutoScalingGroupName", aws_autoscaling_group.app.name]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 3, width = 12, height = 6
        properties = {
          region  = var.region, title = "CPU de la aplicación", view = "timeSeries", stat = "Average", period = 60
          metrics = [["AWS/EC2", "CPUUtilization", "InstanceId", aws_instance.app.id]]
        }
      },
      {
        type = "metric", x = 0, y = 9, width = 12, height = 6
        properties = {
          region = var.region, title = "Memoria y red", view = "timeSeries", stat = "Average", period = 60
          metrics = [
            ["CWAgent", "mem_used_percent", "InstanceId", aws_instance.app.id, { label = "Memoria %" }],
            ["AWS/EC2", "NetworkIn", "InstanceId", aws_instance.app.id, { label = "Red entrada bytes", yAxis = "right" }],
            ["AWS/EC2", "NetworkOut", "InstanceId", aws_instance.app.id, { label = "Red salida bytes", yAxis = "right" }]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 9, width = 12, height = 6
        properties = {
          region = var.region, title = "Latencia y tráfico", view = "timeSeries", stat = "Average", period = 60
          metrics = [
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", aws_lb.app.arn_suffix, "TargetGroup", aws_lb_target_group.app.arn_suffix],
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", aws_lb.app.arn_suffix, "TargetGroup", aws_lb_target_group.app.arn_suffix, { yAxis = "right" }]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 15, width = 12, height = 6
        properties = {
          region = var.region, title = "Métrica de negocio: trabajos procesados y fallidos", view = "timeSeries", stat = "Sum", period = 60
          metrics = [
            ["Crehana/MediaProcessing", "JobsProcessed", { label = "Procesados" }],
            ["Crehana/MediaProcessing", "JobsFailed", { label = "Fallidos" }]
          ]
        }
      },
      {
        type = "log", x = 12, y = 15, width = 12, height = 6
        properties = {
          region = var.region, title = "Logs centralizados", view = "table"
          query  = "SOURCE '${aws_cloudwatch_log_group.containers.name}' | fields @timestamp, @message | sort @timestamp desc | limit 20"
        }
      }
    ]
  })
}
