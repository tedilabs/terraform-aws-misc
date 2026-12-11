###################################################
# Target Tracking Scaling Policies
###################################################

resource "aws_appautoscaling_policy" "target_tracking" {
  for_each = {
    for policy in var.target_tracking_policies :
    policy.name => policy
  }

  region = aws_appautoscaling_target.this.region

  service_namespace  = aws_appautoscaling_target.this.service_namespace
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension

  name        = each.key
  policy_type = "TargetTrackingScaling"

  target_tracking_scaling_policy_configuration {
    target_value = each.value.target_value

    disable_scale_in   = !each.value.scale_in.enabled
    scale_in_cooldown  = each.value.scale_in.cooldown_period
    scale_out_cooldown = each.value.scale_out.cooldown_period

    dynamic "predefined_metric_specification" {
      for_each = each.value.predefined_metric != null ? [each.value.predefined_metric] : []
      iterator = metric

      content {
        predefined_metric_type = metric.value.type
        resource_label         = metric.value.resource_label
      }
    }

    dynamic "customized_metric_specification" {
      for_each = each.value.custom_metric != null ? [each.value.custom_metric] : []
      iterator = metric

      content {
        namespace   = metric.value.namespace
        metric_name = metric.value.name
        statistic   = metric.value.statistic
        unit        = metric.value.unit

        dynamic "dimensions" {
          for_each = metric.value.dimensions
          iterator = dimension

          content {
            name  = dimension.key
            value = dimension.value
          }
        }
      }
    }
  }
}


###################################################
# Step Scaling Policies
###################################################

resource "aws_appautoscaling_policy" "step" {
  for_each = {
    for policy in var.step_scaling_policies :
    policy.name => policy
  }

  region = aws_appautoscaling_target.this.region

  service_namespace  = aws_appautoscaling_target.this.service_namespace
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension

  name        = each.key
  policy_type = "StepScaling"

  step_scaling_policy_configuration {
    adjustment_type          = each.value.adjustment_type
    cooldown                 = each.value.cooldown_period
    metric_aggregation_type  = each.value.metric_aggregation_type
    min_adjustment_magnitude = each.value.min_adjustment_magnitude

    dynamic "step_adjustment" {
      for_each = each.value.steps
      iterator = step

      content {
        metric_interval_lower_bound = step.value.lower_bound
        metric_interval_upper_bound = step.value.upper_bound
        scaling_adjustment          = step.value.adjustment
      }
    }
  }
}


###################################################
# Predictive Scaling Policies
###################################################

resource "aws_appautoscaling_policy" "predictive" {
  for_each = {
    for policy in var.predictive_scaling_policies :
    policy.name => policy
  }

  region = aws_appautoscaling_target.this.region

  service_namespace  = aws_appautoscaling_target.this.service_namespace
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension

  name        = each.key
  policy_type = "PredictiveScaling"

  predictive_scaling_policy_configuration {
    mode                         = each.value.mode
    scheduling_buffer_time       = each.value.scheduling_buffer_time
    max_capacity_breach_behavior = each.value.max_capacity_breach_behavior
    max_capacity_buffer          = each.value.max_capacity_buffer

    dynamic "metric_specification" {
      for_each = each.value.metrics
      iterator = metric

      content {
        target_value = metric.value.target_value

        predefined_metric_pair_specification {
          predefined_metric_type = metric.value.type
          resource_label         = metric.value.resource_label
        }
      }
    }
  }
}
