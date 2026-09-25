# Copyright © Devin B. Royal. All Rights Reserved.

resource "aws_iam_role" "ecs_task_execution" {
  name = "spos-ecs-task-execution"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_ecs_task_definition" "spos" {
  family                   = "spos-platform"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "1024"
  memory                   = "2048"
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  container_definitions = jsonencode([
    {
      name      = "api-gateway"
      image     = var.image
      essential = true
      command   = ["bash", "api_gateway.sh"]
      portMappings = [{ containerPort = 8787, protocol = "tcp" }]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.spos.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "gateway"
        }
      }
    },
    {
      name      = "governance-api"
      image     = var.image
      essential = true
      command   = ["bash", "governance_api.sh"]
      portMappings = [{ containerPort = 8765, protocol = "tcp" }]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.spos.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "governance"
        }
      }
    }
  ])
}
