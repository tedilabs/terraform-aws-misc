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
  name = "scalable-target-alb"
}


###################################################
# Application Load Balancer
###################################################

module "alb" {
  source  = "tedilabs/load-balancer/aws//modules/alb"
  version = "~> 2.0.0"

  name = local.name

  is_public = true
  vpc_id    = data.aws_vpc.default.id
  network_mapping = {
    for az, subnet in data.aws_subnet.default :
    az => {
      subnet = subnet.id
    }
  }

  default_security_group = {
    listener_ingress_ipv4_cidrs = ["0.0.0.0/0"]
  }

  listeners = [
    {
      port                = 80
      protocol            = "HTTP"
      default_action_type = "FORWARD"
      default_action_parameters = {
        target_group = module.target_group.arn
      }
    },
  ]

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

module "target_group" {
  source  = "tedilabs/load-balancer/aws//modules/alb-ip-target-group"
  version = "~> 2.0.0"

  name = local.name

  vpc_id   = data.aws_vpc.default.id
  port     = 80
  protocol = "HTTP"

  health_check = {
    path = "/"
  }

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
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
      portMappings = [
        {
          containerPort = 80
          protocol      = "tcp"
        },
      ]
    },
  ])

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

# The target group must be attached to the listener before the service registers tasks to it.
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
  default_security_group = {
    ingress_rules = [
      {
        id              = "alb"
        protocol        = "tcp"
        from_port       = 80
        to_port         = 80
        security_groups = [module.alb.default_security_group]
      },
    ]
  }
  load_balancers = [
    {
      target_group = module.target_group.arn
      container = {
        name = "app"
        port = 80
      }
    },
  ]

  tags = {
    "project" = "terraform-aws-misc-examples"
  }

  depends_on = [module.alb]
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

  # Keep 1000 requests per task per minute against the real-time traffic, and scale in when the traffic drops.
  target_tracking_policies = [
    {
      name         = "${local.name}-requests"
      target_value = 1000
      predefined_metric = {
        type           = "ALBRequestCountPerTarget"
        resource_label = "${module.alb.arn_suffix}/${module.target_group.arn_suffix}"
      }
    },
  ]

  # Forecast the requests to the target group, and size the tasks by the CPU utilization that the requests cause.
  # Unlike `predefined_metric_pair`, the load metric and the scaling metric can be of different types.
  predictive_scaling_policies = [
    {
      name = "${local.name}-requests-forecast"
      metrics = [
        {
          target_value = 60
          predefined_load_metric = {
            type           = "TotalALBRequestCount"
            resource_label = "${module.alb.arn_suffix}/${module.target_group.arn_suffix}"
          }
          predefined_scaling_metric = {
            type = "ECSServiceAverageCPUUtilization"
          }
        },
      ]
      mode = "ForecastOnly"
    },
  ]

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}
