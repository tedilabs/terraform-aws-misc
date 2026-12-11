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

  name               = each.key
  service_namespace  = aws_appautoscaling_target.this.service_namespace
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension

  schedule   = each.value.schedule
  timezone   = each.value.timezone
  start_time = each.value.start_time
  end_time   = each.value.end_time

  scalable_target_action {
    min_capacity = each.value.min_capacity
    max_capacity = each.value.max_capacity
  }
}
