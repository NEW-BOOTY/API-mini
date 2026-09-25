# Copyright © Devin B. Royal. All Rights Reserved.

terraform {
  required_version = ">= 1.7.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "spos" {
  cidr_block           = "10.80.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = { Name = "spos-production" }
}

resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.spos.id
  cidr_block              = cidrsubnet(aws_vpc.spos.cidr_block, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true
  tags = { Name = "spos-public-${count.index}" }
}

resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.spos.id
  cidr_block        = cidrsubnet(aws_vpc.spos.cidr_block, 8, count.index + 10)
  availability_zone = data.aws_availability_zones.available.names[count.index]
  tags = { Name = "spos-private-${count.index}" }
}

resource "aws_s3_bucket" "artifacts" {
  bucket = var.s3_bucket_name
}

resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_secretsmanager_secret" "runtime" {
  name = "${var.secrets_prefix}/runtime"
}

resource "aws_db_subnet_group" "spos" {
  name       = "spos-rds"
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_db_instance" "postgres" {
  identifier             = "spos-postgres"
  engine                 = "postgres"
  engine_version         = "16"
  instance_class         = var.rds_instance_class
  allocated_storage      = 50
  db_name                = var.database_name
  username               = var.database_username
  manage_master_user_password = true
  db_subnet_group_name   = aws_db_subnet_group.spos.name
  backup_retention_period = 30
  deletion_protection    = true
  skip_final_snapshot    = false
}

resource "aws_elasticache_subnet_group" "spos" {
  name       = "spos-redis"
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_elasticache_replication_group" "redis" {
  replication_group_id       = "spos-redis"
  description                = "SPOS Redis queues and rate-limit state"
  engine                     = "redis"
  node_type                  = var.redis_node_type
  num_cache_clusters         = 2
  automatic_failover_enabled = true
  subnet_group_name          = aws_elasticache_subnet_group.spos.name
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
}

resource "aws_ecs_cluster" "spos" {
  name = "spos-production"
}

resource "aws_cloudwatch_log_group" "spos" {
  name              = "/spos/production"
  retention_in_days = 30
}
