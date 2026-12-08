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


#################### nginx section #############################

resource "docker_volume" "nginx" {
  name = "nginx-logs"
}

resource "docker_image" "nginx" {
  name = "nginx:latest"
}

resource "docker_container" "nginx" {
  name  = "${local.project}-proxy"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.proxy_port
  }

  dynamic "labels" {
    for_each = local.common_labels
    content {
      label = labels.key
      value = labels.value
    }
  }

  networks_advanced {
    name = docker_network.network.name
  }

  volumes {
    volume_name    = docker_volume.nginx.name
    container_path = "/var/log/nginx"
  }

  upload {
    file = "/etc/nginx/conf.d/default.conf"
    content = templatefile("nginx.conf.tftpl", {
      backends = [for c in docker_container.whoami : c.name]
    })
  }

}