variable "region" {
  description = "(Optional) The region in which to create the module resources. If not provided, the module resources will be created in the provider's configured region."
  type        = string
  default     = null
  nullable    = true
}

variable "name" {
  description = "(Required) A name to identify the scalable target. Used for the `Name` tag of the scalable target and the name of the resource group. It does not need to be unique and is not sent to Application Auto Scaling."
  type        = string
  nullable    = false
}

variable "service_namespace" {
  description = "(Required) The namespace of the AWS service that provides the resource. Valid values are `appstream`, `cassandra`, `comprehend`, `custom-resource`, `dynamodb`, `ec2`, `ecs`, `elasticache`, `elasticmapreduce`, `kafka`, `lambda`, `neptune`, `rds`, `sagemaker`, `workspaces`."
  type        = string
  nullable    = false

  validation {
    condition     = contains(keys(local.scalable_dimensions), var.service_namespace)
    error_message = "Valid values for `service_namespace` are ${join(", ", [for namespace in keys(local.scalable_dimensions) : "`${namespace}`"])}."
  }
}

variable "resource_id" {
  description = "(Required) The identifier of the resource associated with the scalable target. The format depends on the service. For example, `service/{cluster-name}/{service-name}` for an ECS service, `table/{table-name}` for a DynamoDB table, `cluster:{cluster-name}` for an Aurora DB cluster, `function:{function-name}:{alias}` for a Lambda alias, and the cluster ARN for an MSK cluster."
  type        = string
  nullable    = false
}

variable "scalable_dimension" {
  description = "(Required) The scalable dimension of the scalable target, in the format `{service-namespace}:{resource-type}:{property}`. Must be one of the scalable dimensions of `service_namespace`. For example, `ecs:service:DesiredCount`, `dynamodb:table:ReadCapacityUnits`, `rds:cluster:ReadReplicaCount`, `lambda:function:ProvisionedConcurrency` and `kafka:broker-storage:VolumeSize`. Use `custom-resource:ResourceType:Property` for a custom resource."
  type        = string
  nullable    = false

  validation {
    condition = (!contains(keys(local.scalable_dimensions), var.service_namespace)
      || contains(lookup(local.scalable_dimensions, var.service_namespace, []), var.scalable_dimension)
    )
    error_message = "Valid values for `scalable_dimension` of the `${var.service_namespace}` service namespace are ${join(", ", [for dimension in lookup(local.scalable_dimensions, var.service_namespace, []) : "`${dimension}`"])}."
  }
}

variable "min_capacity" {
  description = "(Required) The minimum capacity of the scalable target. Scaling policies do not scale in below this value. When the scalable target is registered or updated, Application Auto Scaling raises the current capacity to this value if it is lower."
  type        = number
  nullable    = false

  validation {
    condition     = var.min_capacity >= 0
    error_message = "`min_capacity` must be greater than or equal to `0`."
  }
}

variable "max_capacity" {
  description = "(Required) The maximum capacity of the scalable target. Scaling policies do not scale out above this value. When the scalable target is registered or updated, Application Auto Scaling lowers the current capacity to this value if it is higher."
  type        = number
  nullable    = false

  validation {
    condition     = var.max_capacity >= var.min_capacity
    error_message = "`max_capacity` must be greater than or equal to `min_capacity`."
  }
}

variable "role_arn" {
  description = "(Optional) The ARN of the IAM role that allows Application Auto Scaling to modify the scalable target on your behalf. Required only for services that do not support service-linked roles, such as Amazon EMR. If not provided, Application Auto Scaling uses the service-linked role for the service and creates it if it does not exist."
  type        = string
  default     = null
  nullable    = true
}

variable "suspension" {
  description = <<EOF
  (Optional) The configuration to suspend the scaling activities of the scalable target. Use it to stop scaling temporarily, for example during a deployment or an incident. `suspension` as defined below.
    (Optional) `scale_in` - Whether to suspend the scale-in activities triggered by scaling policies. Defaults to `false`.
    (Optional) `scale_out` - Whether to suspend the scale-out activities triggered by scaling policies. Defaults to `false`.
    (Optional) `scheduled_scaling` - Whether to suspend the scaling activities of scheduled actions. Defaults to `false`.
  EOF
  type = object({
    scale_in          = optional(bool, false)
    scale_out         = optional(bool, false)
    scheduled_scaling = optional(bool, false)
  })
  default  = {}
  nullable = false
}

variable "target_tracking_policies" {
  description = <<EOF
  (Optional) A list of target tracking scaling policies for the scalable target. A target tracking policy adjusts the capacity in proportion to keep a metric at the target value. Application Auto Scaling creates and manages the CloudWatch alarms of the policy. Not supported by EMR (`elasticmapreduce`). Each item of `target_tracking_policies` as defined below.
    (Required) `name` - The name of the scaling policy. Must be unique across `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies`.
    (Required) `target_value` - The target value for the metric.
    (Optional) `predefined_metric` - The predefined metric to track. Exactly one of `predefined_metric`, `custom_metric` or `custom_metric_data_queries` is required. `predefined_metric` as defined below.
      (Required) `type` - The type of the predefined metric, such as `ECSServiceAverageCPUUtilization`, `ALBRequestCountPerTarget`, `DynamoDBReadCapacityUtilization`, `RDSReaderAverageCPUUtilization` and `KafkaBrokerStorageUtilization`.
      (Optional) `resource_label` - The resource label to identify the target group for `ALBRequestCountPerTarget`, in the format `{load-balancer-arn-suffix}/{target-group-arn-suffix}`. Required when `type` is `ALBRequestCountPerTarget`, and cannot be set otherwise.
    (Optional) `custom_metric` - The CloudWatch metric to track. Exactly one of `predefined_metric`, `custom_metric` or `custom_metric_data_queries` is required. The metric must change in inverse proportion to the capacity. `custom_metric` as defined below.
      (Required) `namespace` - The namespace of the metric.
      (Required) `name` - The name of the metric.
      (Optional) `dimensions` - A map of the dimensions of the metric. Defaults to `{}`.
      (Optional) `statistic` - The statistic of the metric. Valid values are `Average`, `Minimum`, `Maximum`, `SampleCount` and `Sum`. Defaults to `Average`.
      (Optional) `unit` - The unit of the metric. If provided, must match the unit of the published metric.
    (Optional) `custom_metric_data_queries` - A list of CloudWatch metric data queries to track the result of a metric math expression, such as the backlog per task. Exactly one of `predefined_metric`, `custom_metric` or `custom_metric_data_queries` is required. The final expression must return a single time series that changes in inverse proportion to the capacity. Not supported by `cassandra`, `dynamodb`, `kafka` and `neptune`. Each item of `custom_metric_data_queries` as defined below.
      (Required) `id` - A short name of the query, unique in the policy, to refer to the query in `expression`. Must start with a lowercase letter, and contain only letters, numbers and underscores.
      (Optional) `expression` - A math expression on the other queries, such as `m1 / m2`. Exactly one of `expression` or `metric` is required.
      (Optional) `metric` - The CloudWatch metric to query. Exactly one of `expression` or `metric` is required. `metric` as defined below.
        (Required) `namespace` - The namespace of the metric.
        (Required) `name` - The name of the metric.
        (Optional) `dimensions` - A map of the dimensions of the metric. Defaults to `{}`.
        (Required) `statistic` - The statistic of the metric, such as `Average` and `Sum`.
        (Optional) `unit` - The unit of the metric. If provided, must match the unit of the published metric.
      (Optional) `label` - A human-readable label of the query.
      (Optional) `return_data` - Whether the query returns the data of the metric to track. With math expressions, set `true` only for the final expression and `false` for the others. Defaults to `true`.
    (Optional) `scale_in` - The configuration for the scale-in of the policy. `scale_in` as defined below.
      (Optional) `enabled` - Whether the policy can scale in. If `false`, the policy only scales out. Scale-in cannot be enabled for MSK broker storage. Defaults to `true`.
      (Optional) `cooldown_period` - The amount of time, in seconds, during which another scale-in is blocked after a scale-in activity. A scale-out during this period ends it. If not provided, the default of the service is used, such as `300` for ECS and `0` for DynamoDB.
    (Optional) `scale_out` - The configuration for the scale-out of the policy. `scale_out` as defined below.
      (Optional) `cooldown_period` - The amount of time, in seconds, to wait for the capacity added by a scale-out activity to take effect. During this period, the policy scales out again only if it needs more capacity than the previous scale-out added. If not provided, the default of the service is used, such as `300` for ECS and `0` for DynamoDB.
  EOF
  type = list(object({
    name         = string
    target_value = number
    predefined_metric = optional(object({
      type           = string
      resource_label = optional(string)
    }))
    custom_metric = optional(object({
      namespace  = string
      name       = string
      dimensions = optional(map(string), {})
      statistic  = optional(string, "Average")
      unit       = optional(string)
    }))
    custom_metric_data_queries = optional(list(object({
      id         = string
      expression = optional(string)
      metric = optional(object({
        namespace  = string
        name       = string
        dimensions = optional(map(string), {})
        statistic  = string
        unit       = optional(string)
      }))
      label       = optional(string)
      return_data = optional(bool, true)
    })))
    scale_in = optional(object({
      enabled         = optional(bool, true)
      cooldown_period = optional(number)
    }), {})
    scale_out = optional(object({
      cooldown_period = optional(number)
    }), {})
  }))
  default  = []
  nullable = false

  validation {
    condition = (!contains(keys(local.scalable_dimensions), var.service_namespace)
      || length(var.target_tracking_policies) == 0
      || contains(local.policy_service_namespaces["TargetTrackingScaling"], var.service_namespace)
    )
    error_message = "`target_tracking_policies` is not supported for the `${var.service_namespace}` service namespace. Supported service namespaces are ${join(", ", [for namespace in sort(local.policy_service_namespaces["TargetTrackingScaling"]) : "`${namespace}`"])}."
  }
  validation {
    condition = alltrue([
      for policy in var.target_tracking_policies :
      length([
        for metric in [policy.predefined_metric, policy.custom_metric, policy.custom_metric_data_queries] :
        metric
        if metric != null
      ]) == 1
    ])
    error_message = "Each of `target_tracking_policies` requires exactly one of `predefined_metric`, `custom_metric` or `custom_metric_data_queries`."
  }
  validation {
    condition = (!contains(keys(local.scalable_dimensions), var.service_namespace)
      || alltrue([
        for policy in var.target_tracking_policies :
        policy.custom_metric_data_queries == null
      ])
      || contains(local.policy_service_namespaces["TargetTrackingScalingCustomMetricDataQueries"], var.service_namespace)
    )
    error_message = "`custom_metric_data_queries` is not supported for the `${var.service_namespace}` service namespace. Supported service namespaces are ${join(", ", [for namespace in sort(local.policy_service_namespaces["TargetTrackingScalingCustomMetricDataQueries"]) : "`${namespace}`"])}."
  }
  validation {
    condition = alltrue([
      for policy in var.target_tracking_policies :
      length(policy.custom_metric_data_queries) > 0
      if policy.custom_metric_data_queries != null
    ])
    error_message = "`custom_metric_data_queries` requires at least one query if provided."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.target_tracking_policies : [
        for query in policy.custom_metric_data_queries :
        (query.expression != null) != (query.metric != null)
      ]
      if policy.custom_metric_data_queries != null
    ]))
    error_message = "Each query of `custom_metric_data_queries` requires exactly one of `expression` or `metric`."
  }
  validation {
    condition = alltrue([
      for policy in var.target_tracking_policies :
      contains(["Average", "Minimum", "Maximum", "SampleCount", "Sum"], policy.custom_metric.statistic)
      if policy.custom_metric != null
    ])
    error_message = "Valid values for `custom_metric.statistic` are `Average`, `Minimum`, `Maximum`, `SampleCount` and `Sum`."
  }
  validation {
    condition = alltrue([
      for policy in var.target_tracking_policies :
      contains(local.target_tracking_predefined_metric_types, policy.predefined_metric.type)
      if policy.predefined_metric != null
    ])
    error_message = "Valid values for `predefined_metric.type` are ${join(", ", [for type in local.target_tracking_predefined_metric_types : "`${type}`"])}."
  }
  validation {
    condition = alltrue([
      for policy in var.target_tracking_policies :
      (policy.predefined_metric.type == "ALBRequestCountPerTarget") == (policy.predefined_metric.resource_label != null)
      if policy.predefined_metric != null
    ])
    error_message = "`predefined_metric.resource_label` is required when `predefined_metric.type` is `ALBRequestCountPerTarget`, and cannot be set otherwise."
  }
}

variable "step_scaling_policies" {
  description = <<EOF
  (Optional) A list of step scaling policies for the scalable target. A step scaling policy adjusts the capacity by steps that depend on the size of the alarm breach. The policy does nothing until a CloudWatch alarm invokes it; create the alarm outside of this module and set the policy ARN from the `step_scaling_policies` output as an alarm action. Not supported by `cassandra`, `comprehend`, `dynamodb`, `elasticache`, `kafka`, `lambda` and `neptune`. Each item of `step_scaling_policies` as defined below.
    (Required) `name` - The name of the scaling policy. Must be unique across `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies`.
    (Required) `adjustment_type` - How to apply `adjustment` of `steps`. Valid values are `ChangeInCapacity` to add or remove the number, `PercentChangeInCapacity` to add or remove the percentage of the current capacity, and `ExactCapacity` to set the capacity to the number.
    (Required) `steps` - A list of the step adjustments. The bounds are the difference between the metric and the alarm threshold. For example, with a threshold of `60`, `lower_bound = 0` and `upper_bound = 10` mean a metric from `60` to `70`. Above the threshold, `lower_bound` is inclusive and `upper_bound` is exclusive; below the threshold, it is the other way around. Each item of `steps` as defined below.
      (Optional) `lower_bound` - The lower bound of the difference between the metric and the alarm threshold. If not provided, the step has no lower bound.
      (Optional) `upper_bound` - The upper bound of the difference between the metric and the alarm threshold. Must be greater than `lower_bound`. If not provided, the step has no upper bound.
      (Required) `adjustment` - The amount to scale by when the metric is within the step. With `ChangeInCapacity` and `PercentChangeInCapacity`, a positive value scales out, and a negative value scales in. With `ExactCapacity`, the capacity to set, which must be non-negative.
    (Optional) `cooldown_period` - The amount of time, in seconds, to wait for a previous scaling activity of the policy to take effect. After a scale-out, the policy scales out again during this period only if a larger step is triggered, and the capacity already added counts toward it. After a scale-in, another scale-in is blocked during this period, and a scale-out ends it. If not provided, `300` is used.
    (Optional) `metric_aggregation_type` - The aggregation type of the metric. Valid values are `Average`, `Minimum` and `Maximum`. Defaults to `Average`.
    (Optional) `min_adjustment_magnitude` - The minimum number to adjust the capacity by when `adjustment_type` is `PercentChangeInCapacity`. For example, with `adjustment = 25` and `min_adjustment_magnitude = 2`, the policy adjusts the capacity of `4` by `2` instead of `1`. Must be a positive integer, and can be set only when `adjustment_type` is `PercentChangeInCapacity`.
  EOF
  type = list(object({
    name            = string
    adjustment_type = string
    steps = list(object({
      lower_bound = optional(number)
      upper_bound = optional(number)
      adjustment  = number
    }))
    cooldown_period          = optional(number)
    metric_aggregation_type  = optional(string, "Average")
    min_adjustment_magnitude = optional(number)
  }))
  default  = []
  nullable = false

  validation {
    condition = (!contains(keys(local.scalable_dimensions), var.service_namespace)
      || length(var.step_scaling_policies) == 0
      || contains(local.policy_service_namespaces["StepScaling"], var.service_namespace)
    )
    error_message = "`step_scaling_policies` is not supported for the `${var.service_namespace}` service namespace. Supported service namespaces are ${join(", ", [for namespace in sort(local.policy_service_namespaces["StepScaling"]) : "`${namespace}`"])}."
  }
  validation {
    condition = alltrue([
      for policy in var.step_scaling_policies :
      contains(["ChangeInCapacity", "ExactCapacity", "PercentChangeInCapacity"], policy.adjustment_type)
    ])
    error_message = "Valid values for `adjustment_type` are `ChangeInCapacity`, `ExactCapacity` and `PercentChangeInCapacity`."
  }
  validation {
    condition = alltrue([
      for policy in var.step_scaling_policies :
      length(policy.steps) > 0
    ])
    error_message = "Each of `step_scaling_policies` requires at least one item in `steps`."
  }
  validation {
    condition = alltrue([
      for policy in var.step_scaling_policies :
      contains(["Average", "Minimum", "Maximum"], policy.metric_aggregation_type)
    ])
    error_message = "Valid values for `metric_aggregation_type` are `Average`, `Minimum` and `Maximum`."
  }
  validation {
    condition = alltrue([
      for policy in var.step_scaling_policies :
      policy.min_adjustment_magnitude == null || policy.adjustment_type == "PercentChangeInCapacity"
    ])
    error_message = "`min_adjustment_magnitude` can be set only when `adjustment_type` is `PercentChangeInCapacity`."
  }
  validation {
    condition = alltrue([
      for policy in var.step_scaling_policies :
      floor(policy.min_adjustment_magnitude) == policy.min_adjustment_magnitude && policy.min_adjustment_magnitude >= 1
      if policy.min_adjustment_magnitude != null
    ])
    error_message = "`min_adjustment_magnitude` must be a positive integer."
  }
}

variable "predictive_scaling_policies" {
  description = <<EOF
  (Optional) A list of predictive scaling policies for the scalable target. A predictive scaling policy forecasts the load from the metric history and scales out ahead of it. Only supported by ECS services (`ecs`). Each item of `predictive_scaling_policies` as defined below.
    (Required) `name` - The name of the scaling policy. Must be unique across `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies`.
    (Required) `metrics` - A list of the metrics to forecast and scale on. Each item requires either `predefined_metric_pair`, or one load metric (`predefined_load_metric` or `custom_load_metric`) and one scaling metric (`predefined_scaling_metric` or `custom_scaling_metric`). Each item of `metrics` as defined below.
      (Required) `target_value` - The target value for the scaling metric.
      (Optional) `predefined_metric_pair` - The predefined pair of a load metric and a scaling metric. `predefined_metric_pair` as defined below.
        (Required) `type` - The type of the predefined metric pair, such as `ECSServiceCPUUtilization` and `ECSServiceMemoryUtilization`.
        (Optional) `resource_label` - The resource label to identify the target group for the ALB metrics, in the format `{load-balancer-arn-suffix}/{target-group-arn-suffix}`. Required when `type` is `ALBRequestCount`, `ALBRequestCountPerTarget` or `TotalALBRequestCount`, and cannot be set otherwise.
      (Optional) `predefined_load_metric` - The predefined load metric, the total load that predictive scaling forecasts. `predefined_load_metric` as defined below.
        (Required) `type` - The type of the predefined load metric, such as `ECSServiceTotalCPUUtilization` and `TotalALBRequestCount`.
        (Optional) `resource_label` - The resource label to identify the target group for the ALB metrics, in the format `{load-balancer-arn-suffix}/{target-group-arn-suffix}`. Required when `type` is `ALBRequestCount`, `ALBRequestCountPerTarget` or `TotalALBRequestCount`, and cannot be set otherwise.
      (Optional) `predefined_scaling_metric` - The predefined scaling metric, the utilization to keep at `target_value`. `predefined_scaling_metric` as defined below.
        (Required) `type` - The type of the predefined scaling metric, such as `ECSServiceAverageCPUUtilization` and `ALBRequestCountPerTarget`.
        (Optional) `resource_label` - The resource label to identify the target group for the ALB metrics, in the format `{load-balancer-arn-suffix}/{target-group-arn-suffix}`. Required when `type` is `ALBRequestCount`, `ALBRequestCountPerTarget` or `TotalALBRequestCount`, and cannot be set otherwise.
      (Optional) `custom_load_metric` - A list of CloudWatch metric data queries for the load metric. Each item of `custom_load_metric` as defined below.
        (Required) `id` - A short name of the query, unique in the policy, to refer to the query in `expression`. Must start with a lowercase letter, and contain only letters, numbers and underscores.
        (Optional) `expression` - A math expression on the other queries, such as `m1 + m2`. Exactly one of `expression` or `metric` is required.
        (Optional) `metric` - The CloudWatch metric to query. Exactly one of `expression` or `metric` is required. `metric` as defined below.
          (Required) `namespace` - The namespace of the metric.
          (Required) `name` - The name of the metric.
          (Optional) `dimensions` - A map of the dimensions of the metric. Defaults to `{}`.
          (Required) `statistic` - The statistic of the metric, such as `Average` and `Sum`.
          (Optional) `unit` - The unit of the metric. If provided, must match the unit of the published metric.
        (Optional) `label` - A human-readable label of the query.
        (Optional) `return_data` - Whether the query returns the data of the metric. With math expressions, set `true` only for the final expression and `false` for the others. Defaults to `true`.
      (Optional) `custom_scaling_metric` - A list of CloudWatch metric data queries for the scaling metric. Each item is the same as an item of `custom_load_metric`.
      (Optional) `custom_capacity_metric` - A list of CloudWatch metric data queries for the capacity of the scalable target, such as the number of running tasks. Each item is the same as an item of `custom_load_metric`.
    (Optional) `mode` - The mode of the predictive scaling policy. Valid values are `ForecastOnly` and `ForecastAndScale`. Start with `ForecastOnly` to evaluate the forecast before it scales the capacity. Defaults to `ForecastOnly`.
    (Optional) `scheduling_buffer_time` - The amount of time, in seconds, to scale out ahead of the forecast. Valid values are from `0` to `3600`. If not provided, `300` is used.
    (Optional) `max_capacity_breach_behavior` - The behavior when the forecast capacity approaches or exceeds `max_capacity`. Valid values are `HonorMaxCapacity` and `IncreaseMaxCapacity`. Defaults to `HonorMaxCapacity`.
    (Optional) `max_capacity_buffer` - The size of the capacity buffer, in percent of the forecast capacity, when the forecast capacity is close to or exceeds `max_capacity`. For example, with a buffer of `10`, a forecast capacity of `50` and a `max_capacity` of `40`, the effective maximum capacity is `55`. Required when `max_capacity_breach_behavior` is `IncreaseMaxCapacity`, and cannot be set otherwise. Valid values are from `0` to `100`.
  EOF
  type = list(object({
    name = string
    metrics = list(object({
      target_value = number
      predefined_metric_pair = optional(object({
        type           = string
        resource_label = optional(string)
      }))
      predefined_load_metric = optional(object({
        type           = string
        resource_label = optional(string)
      }))
      predefined_scaling_metric = optional(object({
        type           = string
        resource_label = optional(string)
      }))
      custom_load_metric = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
      custom_scaling_metric = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
      custom_capacity_metric = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
    }))
    mode                         = optional(string, "ForecastOnly")
    scheduling_buffer_time       = optional(number)
    max_capacity_breach_behavior = optional(string, "HonorMaxCapacity")
    max_capacity_buffer          = optional(number)
  }))
  default  = []
  nullable = false

  validation {
    condition = (!contains(keys(local.scalable_dimensions), var.service_namespace)
      || length(var.predictive_scaling_policies) == 0
      || contains(local.policy_service_namespaces["PredictiveScaling"], var.service_namespace)
    )
    error_message = "`predictive_scaling_policies` is not supported for the `${var.service_namespace}` service namespace. Supported service namespaces are ${join(", ", [for namespace in sort(local.policy_service_namespaces["PredictiveScaling"]) : "`${namespace}`"])}."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      length(policy.metrics) > 0
    ])
    error_message = "Each of `predictive_scaling_policies` requires at least one item in `metrics`."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.predictive_scaling_policies : [
        for metric in policy.metrics :
        (metric.predefined_metric_pair != null
          ? alltrue([
            metric.predefined_load_metric == null,
            metric.custom_load_metric == null,
            metric.predefined_scaling_metric == null,
            metric.custom_scaling_metric == null,
          ])
          : alltrue([
            (metric.predefined_load_metric != null) != (metric.custom_load_metric != null),
            (metric.predefined_scaling_metric != null) != (metric.custom_scaling_metric != null),
          ])
        )
      ]
    ]))
    error_message = "Each of `metrics` requires either `predefined_metric_pair`, or one load metric (`predefined_load_metric` or `custom_load_metric`) and one scaling metric (`predefined_scaling_metric` or `custom_scaling_metric`)."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.predictive_scaling_policies : [
        for metric in policy.metrics : [
          for spec in [metric.predefined_metric_pair, metric.predefined_load_metric, metric.predefined_scaling_metric] :
          contains(local.predictive_predefined_metric_types, spec.type)
          if spec != null
        ]
      ]
    ]))
    error_message = "Valid values for `type` of `predefined_metric_pair`, `predefined_load_metric` and `predefined_scaling_metric` are ${join(", ", [for type in local.predictive_predefined_metric_types : "`${type}`"])}."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.predictive_scaling_policies : [
        for metric in policy.metrics : [
          for spec in [metric.predefined_metric_pair, metric.predefined_load_metric, metric.predefined_scaling_metric] :
          contains(["ALBRequestCount", "ALBRequestCountPerTarget", "TotalALBRequestCount"], spec.type) == (spec.resource_label != null)
          if spec != null
        ]
      ]
    ]))
    error_message = "`resource_label` of `predefined_metric_pair`, `predefined_load_metric` and `predefined_scaling_metric` is required when `type` is `ALBRequestCount`, `ALBRequestCountPerTarget` or `TotalALBRequestCount`, and cannot be set otherwise."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.predictive_scaling_policies : [
        for metric in policy.metrics : [
          for queries in [metric.custom_load_metric, metric.custom_scaling_metric, metric.custom_capacity_metric] :
          length(queries) > 0
          if queries != null
        ]
      ]
    ]))
    error_message = "`custom_load_metric`, `custom_scaling_metric` and `custom_capacity_metric` require at least one query if provided."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.predictive_scaling_policies : [
        for metric in policy.metrics : [
          for queries in [metric.custom_load_metric, metric.custom_scaling_metric, metric.custom_capacity_metric] : [
            for query in queries :
            (query.expression != null) != (query.metric != null)
          ]
          if queries != null
        ]
      ]
    ]))
    error_message = "Each query of `custom_load_metric`, `custom_scaling_metric` and `custom_capacity_metric` requires exactly one of `expression` or `metric`."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      contains(["ForecastOnly", "ForecastAndScale"], policy.mode)
    ])
    error_message = "Valid values for `mode` are `ForecastOnly` and `ForecastAndScale`."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      floor(policy.scheduling_buffer_time) == policy.scheduling_buffer_time
      if policy.scheduling_buffer_time != null
    ])
    error_message = "`scheduling_buffer_time` must be an integer."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      policy.scheduling_buffer_time >= 0 && policy.scheduling_buffer_time <= 3600
      if policy.scheduling_buffer_time != null
    ])
    error_message = "`scheduling_buffer_time` must be from `0` to `3600`."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      contains(["HonorMaxCapacity", "IncreaseMaxCapacity"], policy.max_capacity_breach_behavior)
    ])
    error_message = "Valid values for `max_capacity_breach_behavior` are `HonorMaxCapacity` and `IncreaseMaxCapacity`."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      (policy.max_capacity_breach_behavior == "IncreaseMaxCapacity") == (policy.max_capacity_buffer != null)
    ])
    error_message = "`max_capacity_buffer` is required when `max_capacity_breach_behavior` is `IncreaseMaxCapacity`, and cannot be set otherwise."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      floor(policy.max_capacity_buffer) == policy.max_capacity_buffer
      if policy.max_capacity_buffer != null
    ])
    error_message = "`max_capacity_buffer` must be an integer."
  }
  validation {
    condition = alltrue([
      for policy in var.predictive_scaling_policies :
      policy.max_capacity_buffer >= 0 && policy.max_capacity_buffer <= 100
      if policy.max_capacity_buffer != null
    ])
    error_message = "`max_capacity_buffer` must be from `0` to `100`."
  }
}

variable "scheduled_actions" {
  description = <<EOF
  (Optional) A list of scheduled actions for the scalable target. A scheduled action changes `min_capacity` and `max_capacity` of the scalable target at the scheduled time, and scaling policies keep working within the new range. Terraform reverts the range changed by a scheduled action to `min_capacity` and `max_capacity` of this module on the next apply. Each item of `scheduled_actions` as defined below.
    (Required) `name` - The name of the scheduled action. Must be unique in `scheduled_actions`.
    (Required) `schedule` - The schedule of the action. Supports `at(yyyy-mm-ddThh:mm:ss)` for a one-time action, `rate(value unit)` and `cron(fields)` for a recurring action.
    (Optional) `timezone` - The time zone of `at()` and `cron()` expressions in `schedule`, such as `Asia/Seoul`. Cannot be set with `start_time` or `end_time`. If not provided, `UTC` is used.
    (Optional) `start_time` - The date and time to start the recurring schedule, in RFC 3339 format such as `2026-01-01T00:00:00Z` or `2026-01-01T09:00:00+09:00`. Cannot be set with `timezone`.
    (Optional) `end_time` - The date and time to end the recurring schedule, in RFC 3339 format such as `2026-01-01T00:00:00Z` or `2026-01-01T09:00:00+09:00`. Cannot be set with `timezone`.
    (Optional) `min_capacity` - The minimum capacity to set at the scheduled time. At least one of `min_capacity` or `max_capacity` is required.
    (Optional) `max_capacity` - The maximum capacity to set at the scheduled time. At least one of `min_capacity` or `max_capacity` is required.
  EOF
  type = list(object({
    name         = string
    schedule     = string
    timezone     = optional(string)
    start_time   = optional(string)
    end_time     = optional(string)
    min_capacity = optional(number)
    max_capacity = optional(number)
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(var.scheduled_actions) == length(distinct(var.scheduled_actions[*].name))
    error_message = "The names of `scheduled_actions` must be unique."
  }
  validation {
    condition = alltrue([
      for action in var.scheduled_actions :
      action.min_capacity != null || action.max_capacity != null
    ])
    error_message = "Each of `scheduled_actions` requires at least one of `min_capacity` or `max_capacity`."
  }
  validation {
    condition = alltrue([
      for action in var.scheduled_actions :
      can(regex("^(at|rate|cron)\\(.+\\)$", action.schedule))
    ])
    error_message = "`schedule` must be an `at()`, `rate()` or `cron()` expression."
  }
  validation {
    condition = alltrue([
      for action in var.scheduled_actions :
      action.timezone == null || (action.start_time == null && action.end_time == null)
    ])
    error_message = "`timezone` cannot be set with `start_time` or `end_time`, because `timezone` does not apply to them."
  }
}

variable "tags" {
  description = "(Optional) A map of tags to add to all resources."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "module_tags_enabled" {
  description = "(Optional) Whether to create AWS Resource Tags for the module information."
  type        = bool
  default     = true
  nullable    = false
}


###################################################
# Resource Group
###################################################

variable "resource_group" {
  description = <<EOF
  (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.
    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.
    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.
    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`.
  EOF
  type = object({
    enabled     = optional(bool, true)
    name        = optional(string, "")
    description = optional(string, "Managed by Terraform.")
  })
  default  = {}
  nullable = false
}
