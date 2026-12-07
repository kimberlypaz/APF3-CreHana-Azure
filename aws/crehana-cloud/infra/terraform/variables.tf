variable "region" {
  type    = string
  default = "us-east-2"
}
variable "project_name" {
  type    = string
  default = "crehana-media-demo"
}
variable "db_password" {
  type        = string
  sensitive   = true
  description = "Demo credential stored in local Terraform state; protect the state file."
}

variable "alert_email" {
  type        = string
  description = "Email subscribed to the CloudWatch alert topic. Confirm the SNS subscription from the inbox."
}
