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

    dynamic "customized_metric_specification" {
      for_each = each.value.custom_metric_data_queries != null ? [each.value.custom_metric_data_queries] : []
      iterator = queries

      content {
        dynamic "metrics" {
          for_each = queries.value
          iterator = query

          content {
            id          = query.value.id
            expression  = query.value.expression
            label       = query.value.label
            return_data = query.value.return_data

            dynamic "metric_stat" {
              for_each = query.value.metric != null ? [query.value.metric] : []
              iterator = stat

              content {
                stat = stat.value.statistic
                unit = stat.value.unit

                metric {
                  namespace   = stat.value.namespace
                  metric_name = stat.value.name

                  dynamic "dimensions" {
                    for_each = stat.value.dimensions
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

        dynamic "predefined_metric_pair_specification" {
          for_each = metric.value.predefined_metric_pair != null ? [metric.value.predefined_metric_pair] : []
          iterator = spec

          content {
            predefined_metric_type = spec.value.type
            resource_label         = spec.value.resource_label
          }
        }

        dynamic "predefined_load_metric_specification" {
          for_each = metric.value.predefined_load_metric != null ? [metric.value.predefined_load_metric] : []
          iterator = spec

          content {
            predefined_metric_type = spec.value.type
            resource_label         = spec.value.resource_label
          }
        }

        dynamic "predefined_scaling_metric_specification" {
          for_each = metric.value.predefined_scaling_metric != null ? [metric.value.predefined_scaling_metric] : []
          iterator = spec

          content {
            predefined_metric_type = spec.value.type
            resource_label         = spec.value.resource_label
          }
        }

        dynamic "customized_load_metric_specification" {
          for_each = metric.value.custom_load_metric != null ? [metric.value.custom_load_metric] : []
          iterator = spec

          content {
            dynamic "metric_data_query" {
              for_each = spec.value
              iterator = query

              content {
                id          = query.value.id
                expression  = query.value.expression
                label       = query.value.label
                return_data = query.value.return_data

                dynamic "metric_stat" {
                  for_each = query.value.metric != null ? [query.value.metric] : []
                  iterator = stat

                  content {
                    stat = stat.value.statistic
                    unit = stat.value.unit

                    metric {
                      namespace   = stat.value.namespace
                      metric_name = stat.value.name

                      dynamic "dimension" {
                        for_each = stat.value.dimensions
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
            }
          }
        }

        dynamic "customized_scaling_metric_specification" {
          for_each = metric.value.custom_scaling_metric != null ? [metric.value.custom_scaling_metric] : []
          iterator = spec

          content {
            dynamic "metric_data_query" {
              for_each = spec.value
              iterator = query

              content {
                id          = query.value.id
                expression  = query.value.expression
                label       = query.value.label
                return_data = query.value.return_data

                dynamic "metric_stat" {
                  for_each = query.value.metric != null ? [query.value.metric] : []
                  iterator = stat

                  content {
                    stat = stat.value.statistic
                    unit = stat.value.unit

                    metric {
                      namespace   = stat.value.namespace
                      metric_name = stat.value.name

                      dynamic "dimension" {
                        for_each = stat.value.dimensions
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
            }
          }
        }

        dynamic "customized_capacity_metric_specification" {
          for_each = metric.value.custom_capacity_metric != null ? [metric.value.custom_capacity_metric] : []
          iterator = spec

          content {
            dynamic "metric_data_query" {
              for_each = spec.value
              iterator = query

              content {
                id          = query.value.id
                expression  = query.value.expression
                label       = query.value.label
                return_data = query.value.return_data

                dynamic "metric_stat" {
                  for_each = query.value.metric != null ? [query.value.metric] : []
                  iterator = stat

                  content {
                    stat = stat.value.statistic
                    unit = stat.value.unit

                    metric {
                      namespace   = stat.value.namespace
                      metric_name = stat.value.name

                      dynamic "dimension" {
                        for_each = stat.value.dimensions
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
            }
          }
        }
      }
    }
  }
}
