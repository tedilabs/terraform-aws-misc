output "region" {
  description = "The AWS region this module resources resides in."
  value       = aws_appautoscaling_target.this.region
}

output "arn" {
  description = "The ARN of the scalable target."
  value       = aws_appautoscaling_target.this.arn
}

output "id" {
  description = "The ID of the scalable target."
  value       = aws_appautoscaling_target.this.id
}

output "name" {
  description = "The name to identify the scalable target."
  value       = local.metadata.name
}

output "service_namespace" {
  description = "The namespace of the AWS service that provides the resource."
  value       = aws_appautoscaling_target.this.service_namespace
}

output "resource_id" {
  description = "The identifier of the resource associated with the scalable target."
  value       = aws_appautoscaling_target.this.resource_id
}

output "scalable_dimension" {
  description = "The scalable dimension of the scalable target."
  value       = aws_appautoscaling_target.this.scalable_dimension
}

output "min_capacity" {
  description = "The minimum capacity of the scalable target."
  value       = aws_appautoscaling_target.this.min_capacity
}

output "max_capacity" {
  description = "The maximum capacity of the scalable target."
  value       = aws_appautoscaling_target.this.max_capacity
}

output "role_arn" {
  description = "The ARN of the IAM role that allows Application Auto Scaling to modify the scalable target."
  value       = aws_appautoscaling_target.this.role_arn
}

output "suspension" {
  description = "The configuration to suspend the scaling activities of the scalable target."
  value = {
    scale_in          = one(aws_appautoscaling_target.this.suspended_state[*].dynamic_scaling_in_suspended)
    scale_out         = one(aws_appautoscaling_target.this.suspended_state[*].dynamic_scaling_out_suspended)
    scheduled_scaling = one(aws_appautoscaling_target.this.suspended_state[*].scheduled_scaling_suspended)
  }
}

output "scheduled_actions" {
  description = "A map of the scheduled actions for the scalable target. Each key is the name of the scheduled action."
  value = {
    for name, action in aws_appautoscaling_scheduled_action.this :
    name => {
      arn          = action.arn
      name         = action.name
      schedule     = action.schedule
      timezone     = action.timezone
      start_time   = action.start_time
      end_time     = action.end_time
      min_capacity = try(tonumber(action.scalable_target_action[0].min_capacity), null)
      max_capacity = try(tonumber(action.scalable_target_action[0].max_capacity), null)
    }
  }
}

output "resource_group" {
  description = "The resource group created to manage resources in this module."
  value = merge(
    {
      enabled = var.resource_group.enabled && var.module_tags_enabled
    },
    (var.resource_group.enabled && var.module_tags_enabled
      ? {
        arn  = module.resource_group[0].arn
        name = module.resource_group[0].name
      }
      : {}
    )
  )
}
