output "web_url" {
  description = "Output of the web URL"
  value       = "http://localhost:${var.web_port}"
}

output "network_name" {
  description = "The name of the docker network"
  value       = docker_network.lab2-net.name
}

output "web_container_name" {
  description = "The name of the web container"
  value       = docker_container.nginx.name
}