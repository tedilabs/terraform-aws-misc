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
  name = "scalable-target-metric-math"
}


###################################################
# SQS Queues
###################################################

resource "aws_sqs_queue" "this" {
  for_each = toset(["high", "low"])

  name = "${local.name}-${each.key}-priority"

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}


###################################################
# ECS Service
###################################################

# Container Insights publishes `RunningTaskCount` of the service.
module "cluster" {
  source  = "tedilabs/ecs/aws//modules/cluster"
  version = "~> 0.3.0"

  name = local.name

  container_insights = {
    mode = "ENABLED"
  }

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

# Replace the image with a worker that consumes both queues and publishes `WorkerUtilization`.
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
      name      = "worker"
      image     = "public.ecr.aws/nginx/nginx:stable"
      essential = true
    },
  ])

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}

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

# ECS scales out when any of the policies needs more tasks, and scales in only when all of them allow it.
module "scalable_target" {
  source = "../../modules/scalable-target"
  # source  = "tedilabs/misc/aws//modules/scalable-target"
  # version = "~> 0.14.0"

  name = module.service.name

  service_namespace  = "ecs"
  resource_id        = "service/${module.cluster.name}/${module.service.name}"
  scalable_dimension = "ecs:service:DesiredCount"

  min_capacity = 1
  max_capacity = 20

  target_tracking_policies = [
    # A single metric query, with an extended statistic that `custom_metric` does not support.
    # Keep the 90th percentile of the utilization that each task publishes at 70 percent.
    {
      name         = "${local.name}-utilization-p90"
      target_value = 70
      custom_metric_data_queries = [
        {
          id = "utilization"
          metric = {
            namespace = "QueueWorker"
            name      = "WorkerUtilization"
            dimensions = {
              ServiceName = module.service.name
            }
            statistic = "p90"
          }
        },
      ]
    },

    # Metric queries and an expression on them.
    # Keep the backlog of the high-priority queue at 10 messages per task.
    {
      name         = "${local.name}-high-priority-backlog-per-task"
      target_value = 10
      custom_metric_data_queries = [
        {
          id    = "high"
          label = "The number of messages in the high-priority queue"
          metric = {
            namespace = "AWS/SQS"
            name      = "ApproximateNumberOfMessagesVisible"
            dimensions = {
              QueueName = aws_sqs_queue.this["high"].name
            }
            statistic = "Sum"
          }
          return_data = false
        },
        {
          id    = "tasks"
          label = "The number of running tasks"
          metric = {
            namespace = "ECS/ContainerInsights"
            name      = "RunningTaskCount"
            dimensions = {
              ClusterName = module.cluster.name
              ServiceName = module.service.name
            }
            statistic = "Average"
          }
          return_data = false
        },
        {
          id          = "backlog_per_task"
          label       = "The backlog of the high-priority queue per task"
          expression  = "high / tasks"
          return_data = true
        },
      ]
    },

    # Expressions that refer to another expression.
    # Keep the backlog of both queues at 100 messages per task. `FILL` counts a missing data point as no message.
    {
      name         = "${local.name}-total-backlog-per-task"
      target_value = 100
      custom_metric_data_queries = [
        {
          id    = "high"
          label = "The number of messages in the high-priority queue"
          metric = {
            namespace = "AWS/SQS"
            name      = "ApproximateNumberOfMessagesVisible"
            dimensions = {
              QueueName = aws_sqs_queue.this["high"].name
            }
            statistic = "Sum"
          }
          return_data = false
        },
        {
          id    = "low"
          label = "The number of messages in the low-priority queue"
          metric = {
            namespace = "AWS/SQS"
            name      = "ApproximateNumberOfMessagesVisible"
            dimensions = {
              QueueName = aws_sqs_queue.this["low"].name
            }
            statistic = "Sum"
          }
          return_data = false
        },
        {
          id    = "tasks"
          label = "The number of running tasks"
          metric = {
            namespace = "ECS/ContainerInsights"
            name      = "RunningTaskCount"
            dimensions = {
              ClusterName = module.cluster.name
              ServiceName = module.service.name
            }
            statistic = "Average"
          }
          return_data = false
        },
        {
          id          = "backlog"
          label       = "The number of messages in both queues"
          expression  = "FILL(high, 0) + FILL(low, 0)"
          return_data = false
        },
        {
          id          = "backlog_per_task"
          label       = "The backlog of both queues per task"
          expression  = "backlog / tasks"
          return_data = true
        },
      ]
    },
  ]

  # Custom load, scaling and capacity metrics, for the load that the predefined metrics do not describe.
  # Forecast the messages sent to both queues, and keep the average utilization of the tasks at 60 percent.
  predictive_scaling_policies = [
    {
      name = "${local.name}-messages-forecast"
      metrics = [
        {
          target_value = 60
          custom_load_metric = [
            {
              id    = "high"
              label = "The number of messages sent to the high-priority queue"
              metric = {
                namespace = "AWS/SQS"
                name      = "NumberOfMessagesSent"
                dimensions = {
                  QueueName = aws_sqs_queue.this["high"].name
                }
                statistic = "Sum"
              }
              return_data = false
            },
            {
              id    = "low"
              label = "The number of messages sent to the low-priority queue"
              metric = {
                namespace = "AWS/SQS"
                name      = "NumberOfMessagesSent"
                dimensions = {
                  QueueName = aws_sqs_queue.this["low"].name
                }
                statistic = "Sum"
              }
              return_data = false
            },
            {
              id          = "messages"
              label       = "The number of messages sent to both queues"
              expression  = "FILL(high, 0) + FILL(low, 0)"
              return_data = true
            },
          ]
          custom_scaling_metric = [
            {
              id = "utilization"
              metric = {
                namespace = "QueueWorker"
                name      = "WorkerUtilization"
                dimensions = {
                  ServiceName = module.service.name
                }
                statistic = "Average"
              }
            },
          ]
          custom_capacity_metric = [
            {
              id = "tasks"
              metric = {
                namespace = "ECS/ContainerInsights"
                name      = "RunningTaskCount"
                dimensions = {
                  ClusterName = module.cluster.name
                  ServiceName = module.service.name
                }
                statistic = "Average"
              }
            },
          ]
        },
      ]
      mode = "ForecastOnly"
    },
  ]

  tags = {
    "project" = "terraform-aws-misc-examples"
  }
}
