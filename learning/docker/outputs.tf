output "nginx_container_id" {
  description = "ID of the Docker container"
  value       = docker_container.nginx.id
}

output "nginx_image_id" {
  description = "ID of the Docker image"
  value       = docker_image.nginx.id
}

output "container_id" {
  description = "ID of the Docker container"
  value       = docker_container.apache.id
}

output "apache_image_id" {
  description = "ID of the Docker image"
  value       = docker_image.apache.id
}
