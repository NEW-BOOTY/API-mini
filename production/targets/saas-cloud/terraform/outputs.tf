# Copyright © Devin B. Royal. All Rights Reserved.

output "postgres_endpoint" {
  value = aws_db_instance.postgres.address
}

output "redis_primary_endpoint" {
  value = aws_elasticache_replication_group.redis.primary_endpoint_address
}

output "artifact_bucket" {
  value = aws_s3_bucket.artifacts.bucket
}

output "ecs_cluster" {
  value = aws_ecs_cluster.spos.name
}

output "runtime_secret" {
  value = aws_secretsmanager_secret.runtime.name
}
