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

module "cluster" {
  source  = "tedilabs/ecs/aws//modules/cluster"
  version = "~> 0.3.0"

  name = local.name

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

module "task_definition" {
  source  = "tedilabs/ecs/aws//modules/task-definition"
  version = "~> 0.3.0"

  name = local.name

  runtime = {
    launch_types = ["FARGATE"]
  }
  resources = {
    cpu    = "256"
    memory = "512"
  }
  network_mode = "awsvpc"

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

# The `service` module ignores changes to the desired count, which Application Auto Scaling changes.
module "service" {
  source  = "tedilabs/ecs/aws//modules/service"
  version = "~> 0.3.0"

  name            = local.name
  cluster         = module.cluster.name
  task_definition = module.task_definition.arn

  runtime = {
    launch_type = "FARGATE"
  }
  task_tags_propagation = {
    source = "SERVICE"
  }
  network_configuration = {
    subnets                              = values(data.aws_subnet.default)[*].id
    public_ip_address_assignment_enabled = true
  }

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}


###################################################
# Scalable Target
###################################################

module "scalable_target" {
  source = "../../modules/scalable-target"
  # source  = "tedilabs/misc/aws//modules/scalable-target"
  # version = "~> 0.14.0"

  name = module.service.name

  service_namespace  = "ecs"
  resource_id        = "service/${module.cluster.name}/${module.service.name}"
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
          target_value = 60
          predefined_metric_pair = {
            type = "ECSServiceCPUUtilization"
          }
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
    ClusterName = module.cluster.name
    ServiceName = module.service.name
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
