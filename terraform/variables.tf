variable "region" {
  description = "AWS region for the lab VM"
  type        = string
  default     = "ap-south-1"
}

variable "owner" {
  description = "Tag value identifying who owns these resources"
  type        = string
  default     = "sadik"
}

variable "instance_type" {
  description = "EC2 size. t3a.xlarge = 4 vCPU / 16 GiB, enough for a 3-node kind cluster + Prometheus stack + GratitudeApp"
  type        = string
  default     = "t3a.xlarge"
}

variable "root_volume_gb" {
  description = "Root EBS volume size (gp3)"
  type        = number
  default     = 40
}

variable "allowed_cidr" {
  description = "CIDR allowed to reach SSH / web ports. Leave empty to auto-detect your current public IP (/32)."
  type        = string
  default     = ""
}

variable "budget_email" {
  description = "If set, creates a monthly AWS Budget that emails this address at 80% and 100% of budget_limit_usd"
  type        = string
  default     = ""
}

variable "budget_limit_usd" {
  description = "Monthly budget limit in USD"
  type        = number
  default     = 10
}

variable "vpc_cidr" {
  description = "CIDR for the lab VPC (one public subnet is carved from it)"
  type        = string
  default     = "10.50.0.0/16"
}
