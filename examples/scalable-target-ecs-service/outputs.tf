output "service" {
  description = "The ECS service."
  value = {
    name    = module.service.name
    cluster = module.cluster.name
  }
}

output "scalable_target" {
  description = "The scalable target for the desired count of the ECS service."
  value       = module.scalable_target
}

output "cpu_spike_alarm" {
  description = "The CloudWatch alarm that invokes the step scaling policy."
  value = {
    name = aws_cloudwatch_metric_alarm.cpu_spike.alarm_name
    arn  = aws_cloudwatch_metric_alarm.cpu_spike.arn
  }
}
