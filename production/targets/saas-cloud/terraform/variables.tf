# Copyright © Devin B. Royal. All Rights Reserved.

variable "aws_region" { type = string }
variable "domain" { type = string }
variable "image" { type = string }
variable "secrets_prefix" { type = string }
variable "database_name" { type = string default = "spos" }
variable "database_username" { type = string default = "spos" }
variable "rds_instance_class" { type = string default = "db.t4g.medium" }
variable "redis_node_type" { type = string default = "cache.t4g.small" }
variable "s3_bucket_name" { type = string }
