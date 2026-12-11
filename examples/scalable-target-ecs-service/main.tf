provider "aws" {
  region = "us-east-1"
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnet" "default" {
  for_each = toset(["use1-az1", "use1-az2"])

  vpc_id               = data.aws_vpc.default.id
  availability_zone_id = each.key
  default_for_az       = true
}

locals {
  name = "scalable-target-example"
}


###################################################
# ECS Service
###################################################

resource "aws_ecs_cluster" "this" {
  name = local.name

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

resource "aws_ecs_task_definition" "this" {
  family                   = local.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512

  container_definitions = jsonencode([
    {
      name      = "app"
      image     = "public.ecr.aws/nginx/nginx:stable"
      essential = true
    },
  ])

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

resource "aws_ecs_service" "this" {
  name            = local.name
  cluster         = aws_ecs_cluster.this.arn
  task_definition = aws_ecs_task_definition.this.arn
  launch_type     = "FARGATE"
  desired_count   = 1

  network_configuration {
    subnets          = values(data.aws_subnet.default)[*].id
    assign_public_ip = true
  }

  tags = {
    "project" = "terraform-aws-misc-examples"
  }

  lifecycle {
    # Application Auto Scaling changes the desired count outside Terraform.
    ignore_changes = [desired_count]
  }
}


###################################################
# Scalable Target
###################################################

module "scalable_target" {
  source = "../../modules/scalable-target"
  # source  = "tedilabs/misc/aws//modules/scalable-target"
  # version = "~> 0.14.0"

  name = aws_ecs_service.this.name

  service_namespace  = "ecs"
  resource_id        = "service/${aws_ecs_cluster.this.name}/${aws_ecs_service.this.name}"
  scalable_dimension = "ecs:service:DesiredCount"

  min_capacity = 1
  max_capacity = 10

  # Keep the average CPU utilization at 60 percent.
  target_tracking_policies = [
    {
      name         = "${local.name}-cpu"
      target_value = 60
      predefined_metric = {
        type = "ECSServiceAverageCPUUtilization"
      }
      scale_in = {
        cooldown_period = 300
      }
      scale_out = {
        cooldown_period = 60
      }
    },
  ]

  # Add tasks faster than the target tracking policy when CPU utilization spikes.
  # Invoked by `aws_cloudwatch_metric_alarm.cpu_spike`.
  step_scaling_policies = [
    {
      name            = "${local.name}-cpu-spike"
      adjustment_type = "ChangeInCapacity"
      steps = [
        { lower_bound = 0, upper_bound = 10, adjustment = 2 },
        { lower_bound = 10, adjustment = 4 },
      ]
      cooldown_period = 120
    },
  ]

  # Forecast the CPU load without scaling. Switch `mode` to `ForecastAndScale` after evaluating the forecast.
  predictive_scaling_policies = [
    {
      name = "${local.name}-cpu-forecast"
      metrics = [
        {
          type         = "ECSServiceCPUUtilization"
          target_value = 60
        },
      ]
      mode                   = "ForecastOnly"
      scheduling_buffer_time = 600
    },
  ]

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}


###################################################
# CloudWatch Alarm for Step Scaling
###################################################

resource "aws_cloudwatch_metric_alarm" "cpu_spike" {
  alarm_name        = "${local.name}-cpu-spike"
  alarm_description = "Invoke the step scaling policy when the CPU utilization is 85 percent or higher."

  namespace   = "AWS/ECS"
  metric_name = "CPUUtilization"
  dimensions = {
    ClusterName = aws_ecs_cluster.this.name
    ServiceName = aws_ecs_service.this.name
  }
  statistic = "Average"
  period    = 60

  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 85
  evaluation_periods  = 2

  alarm_actions = [
    module.scalable_target.step_scaling_policies["${local.name}-cpu-spike"].arn,
  ]

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}
