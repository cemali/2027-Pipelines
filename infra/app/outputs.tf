output "url" {
  description = "Address of the environment."
  value       = local.url
}

output "release" {
  description = "What Ansible needs to steer the release."
  value = {
    cluster             = aws_ecs_cluster.main.name
    service             = aws_ecs_service.app.name
    task_definition_arn = aws_ecs_task_definition.app.arn
    release_url         = local.url
    release_version     = var.app_version
    bake_minutes        = var.bake_minutes
    image               = var.image
    color               = var.color
    simulate_failure    = var.simulate_failure
  }
}
