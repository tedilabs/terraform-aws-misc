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
    condition = contains([
      "appstream",
      "cassandra",
      "comprehend",
      "custom-resource",
      "dynamodb",
      "ec2",
      "ecs",
      "elasticache",
      "elasticmapreduce",
      "kafka",
      "lambda",
      "neptune",
      "rds",
      "sagemaker",
      "workspaces",
    ], var.service_namespace)
    error_message = "Valid values for `service_namespace` are `appstream`, `cassandra`, `comprehend`, `custom-resource`, `dynamodb`, `ec2`, `ecs`, `elasticache`, `elasticmapreduce`, `kafka`, `lambda`, `neptune`, `rds`, `sagemaker`, `workspaces`."
  }
}

variable "resource_id" {
  description = "(Required) The identifier of the resource associated with the scalable target. The format depends on the service. For example, `service/{cluster-name}/{service-name}` for an ECS service, `table/{table-name}` for a DynamoDB table, `cluster:{cluster-name}` for an Aurora DB cluster, `function:{function-name}:{alias}` for a Lambda alias, and the cluster ARN for an MSK cluster."
  type        = string
  nullable    = false
}

variable "scalable_dimension" {
  description = "(Required) The scalable dimension of the scalable target, in the format `{service-namespace}:{resource-type}:{property}`. For example, `ecs:service:DesiredCount`, `dynamodb:table:ReadCapacityUnits`, `rds:cluster:ReadReplicaCount`, `lambda:function:ProvisionedConcurrency` and `kafka:broker-storage:VolumeSize`."
  type        = string
  nullable    = false

  validation {
    condition     = startswith(var.scalable_dimension, "${var.service_namespace}:")
    error_message = "`scalable_dimension` must start with `service_namespace` followed by `:`."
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
