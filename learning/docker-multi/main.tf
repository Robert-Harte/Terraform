provider "docker" {
  host = "unix:///var/run/docker.sock" # This specifies the Docker host to connect to. In this case, it is using the Unix socket for Docker.
}
resource "docker_network" "network" {
  name = "whoami-network"
}

resource "docker_image" "whoami" {
  name = "traefik/whoami:latest"
}

resource "docker_container" "whoami" {
  for_each = var.backend_names
  name     = "${local.project}-${each.key}"
  image    = docker_image.whoami.image_id
  networks_advanced {
    name = docker_network.network.name
  }

  dynamic "labels" {
    for_each = local.common_labels
    content {
      label = labels.key
      value = labels.value
    }
  }

}