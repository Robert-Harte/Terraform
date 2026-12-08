output "proxy_url" {
  description = "The proxy url"
  value       = "http://localhost:${docker_container.nginx.ports[0].external}"
}

output "backend_names" {
  description = "List of the backends"
  value       = [for d in docker_container.backend : d.name]
}

output "network_id" {
  description = "Network id"
  value       = docker_network.network.id
}