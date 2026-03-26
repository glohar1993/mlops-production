variable "project"     { type = string }
variable "environment" { type = string }
variable "vpc_id"      { type = string }

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnets for RDS (not public-facing)"
}

variable "allowed_security_group_ids" {
  type        = list(string)
  description = "Security groups allowed to connect to PostgreSQL (EKS node SG, MLflow EC2 SG)"
}

variable "instance_class" {
  type    = string
  default = "db.t3.micro"   # upgrade to db.t3.small or db.t3.medium for production
}
