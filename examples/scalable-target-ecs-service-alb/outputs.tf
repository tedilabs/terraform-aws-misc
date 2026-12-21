output "alb" {
  description = "The Application Load Balancer in front of the ECS service."
  value = {
    name   = module.alb.name
    domain = module.alb.domain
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
