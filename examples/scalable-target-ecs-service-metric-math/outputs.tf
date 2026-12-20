output "queues" {
  description = "The SQS queues that the ECS service consumes."
  value = {
    for priority, queue in aws_sqs_queue.this :
    priority => {
      name = queue.name
      url  = queue.url
    }
  }
}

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
