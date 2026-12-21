locals {
  metadata = {
    package = "terraform-aws-misc"
    version = trimspace(file("${path.module}/../../VERSION"))
    module  = basename(path.module)
    name    = var.name
  }
  module_tags = var.module_tags_enabled ? {
    "module.terraform.io/package"   = local.metadata.package
    "module.terraform.io/version"   = local.metadata.version
    "module.terraform.io/name"      = local.metadata.module
    "module.terraform.io/full-name" = "${local.metadata.package}/${local.metadata.module}"
    "module.terraform.io/instance"  = local.metadata.name
  } : {}
}

locals {
  # Scalable dimensions supported by each service namespace of Application Auto Scaling.
  # https://docs.aws.amazon.com/autoscaling/application/APIReference/API_RegisterScalableTarget.html
  scalable_dimensions = {
    "appstream" = [
      "appstream:fleet:DesiredCapacity",
    ]
    "cassandra" = [
      "cassandra:table:ReadCapacityUnits",
      "cassandra:table:WriteCapacityUnits",
    ]
    "comprehend" = [
      "comprehend:document-classifier-endpoint:DesiredInferenceUnits",
      "comprehend:entity-recognizer-endpoint:DesiredInferenceUnits",
    ]
    "custom-resource" = [
      "custom-resource:ResourceType:Property",
    ]
    "dynamodb" = [
      "dynamodb:table:ReadCapacityUnits",
      "dynamodb:table:WriteCapacityUnits",
      "dynamodb:index:ReadCapacityUnits",
      "dynamodb:index:WriteCapacityUnits",
    ]
    "ec2" = [
      "ec2:spot-fleet-request:TargetCapacity",
    ]
    "ecs" = [
      "ecs:service:DesiredCount",
    ]
    "elasticache" = [
      "elasticache:cache-cluster:Nodes",
      "elasticache:replication-group:NodeGroups",
      "elasticache:replication-group:Replicas",
    ]
    "elasticmapreduce" = [
      "elasticmapreduce:instancegroup:InstanceCount",
    ]
    "kafka" = [
      "kafka:broker-storage:VolumeSize",
    ]
    "lambda" = [
      "lambda:function:ProvisionedConcurrency",
    ]
    "neptune" = [
      "neptune:cluster:ReadReplicaCount",
    ]
    "rds" = [
      "rds:cluster:ReadReplicaCount",
    ]
    "sagemaker" = [
      "sagemaker:variant:DesiredInstanceCount",
      "sagemaker:variant:DesiredProvisionedConcurrency",
      "sagemaker:inference-component:DesiredCopyCount",
    ]
    "workspaces" = [
      "workspaces:workspacespool:DesiredUserSessions",
    ]
  }
}

locals {
  # Predefined metric types of target tracking scaling policies.
  # https://docs.aws.amazon.com/autoscaling/application/APIReference/API_PredefinedMetricSpecification.html
  target_tracking_predefined_metric_types = [
    "ALBRequestCountPerTarget",
    "AppStreamAverageCapacityUtilization",
    "CassandraReadCapacityUtilization",
    "CassandraWriteCapacityUtilization",
    "ComprehendInferenceUtilization",
    "DynamoDBReadCapacityUtilization",
    "DynamoDBWriteCapacityUtilization",
    "EC2SpotFleetRequestAverageCPUUtilization",
    "EC2SpotFleetRequestAverageNetworkIn",
    "EC2SpotFleetRequestAverageNetworkOut",
    "ECSServiceAverageCPUUtilization",
    "ECSServiceAverageCPUUtilizationHighResolution",
    "ECSServiceAverageMemoryUtilization",
    "ECSServiceAverageMemoryUtilizationHighResolution",
    "ElastiCacheDatabaseCapacityUsageCountedForEvictPercentage",
    "ElastiCacheDatabaseMemoryUsageCountedForEvictPercentage",
    "ElastiCacheDatabaseMemoryUsagePercentage",
    "ElastiCacheEngineCPUUtilization",
    "ElastiCachePrimaryEngineCPUUtilization",
    "ElastiCacheReplicaEngineCPUUtilization",
    "KafkaBrokerStorageUtilization",
    "LambdaProvisionedConcurrencyUtilization",
    "NeptuneReaderAverageCPUUtilization",
    "RDSReaderAverageCPUUtilization",
    "RDSReaderAverageDatabaseConnections",
    "SageMakerInferenceComponentConcurrentRequestsPerCopyHighResolution",
    "SageMakerInferenceComponentInvocationsPerCopy",
    "SageMakerVariantConcurrentRequestsPerModelHighResolution",
    "SageMakerVariantInvocationsPerInstance",
    "SageMakerVariantProvisionedConcurrencyUtilization",
    "WorkSpacesAverageUserSessionsCapacityUtilization",
  ]

  # Predefined metric types of predictive scaling policies, for metric pairs, load metrics and scaling metrics.
  # https://docs.aws.amazon.com/autoscaling/application/APIReference/API_PredictiveScalingPredefinedMetricPairSpecification.html
  predictive_predefined_metric_types = [
    "ALBRequestCount",
    "ALBRequestCountPerTarget",
    "ECSServiceAverageCPUUtilization",
    "ECSServiceAverageMemoryUtilization",
    "ECSServiceCPUUtilization",
    "ECSServiceMemoryUtilization",
    "ECSServiceTotalCPUUtilization",
    "ECSServiceTotalMemoryUtilization",
    "TotalALBRequestCount",
  ]
}

locals {
  # Service namespaces that support each scaling policy type, and `custom_metric_data_queries` of target tracking scaling policies.
  # https://docs.aws.amazon.com/autoscaling/application/APIReference/API_PutScalingPolicy.html
  policy_service_namespaces = {
    "TargetTrackingScaling" = setsubtract(keys(local.scalable_dimensions), ["elasticmapreduce"])
    "StepScaling"           = setsubtract(keys(local.scalable_dimensions), ["cassandra", "comprehend", "dynamodb", "elasticache", "kafka", "lambda", "neptune"])
    "PredictiveScaling"     = ["ecs"]

    # https://docs.aws.amazon.com/autoscaling/application/userguide/application-auto-scaling-target-tracking-metric-math.html#metric-math-limitations
    "TargetTrackingScalingCustomMetricDataQueries" = setsubtract(keys(local.scalable_dimensions), ["cassandra", "dynamodb", "elasticmapreduce", "kafka", "neptune"])
  }
}

locals {
  policy_names = concat(
    var.target_tracking_policies[*].name,
    var.step_scaling_policies[*].name,
    var.predictive_scaling_policies[*].name,
  )
}


###################################################
# Scalable Target
###################################################

resource "aws_appautoscaling_target" "this" {
  region = var.region

  service_namespace  = var.service_namespace
  resource_id        = var.resource_id
  scalable_dimension = var.scalable_dimension

  min_capacity = var.min_capacity
  max_capacity = var.max_capacity

  role_arn = var.role_arn

  suspended_state {
    dynamic_scaling_in_suspended  = var.suspension.scale_in
    dynamic_scaling_out_suspended = var.suspension.scale_out
    scheduled_scaling_suspended   = var.suspension.scheduled_scaling
  }

  tags = merge(
    {
      "Name" = local.metadata.name
    },
    local.module_tags,
    var.tags,
  )

  lifecycle {
    precondition {
      condition     = length(local.policy_names) == length(distinct(local.policy_names))
      error_message = "The names of `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies` must be unique across all of them."
    }
  }
}


###################################################
# Scheduled Actions
###################################################

resource "aws_appautoscaling_scheduled_action" "this" {
  for_each = {
    for action in var.scheduled_actions :
    action.name => action
  }

  region = aws_appautoscaling_target.this.region

  service_namespace  = aws_appautoscaling_target.this.service_namespace
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension

  name = each.key

  schedule   = each.value.schedule
  timezone   = each.value.timezone
  start_time = each.value.start_time
  end_time   = each.value.end_time

  scalable_target_action {
    min_capacity = each.value.min_capacity
    max_capacity = each.value.max_capacity
  }
}
