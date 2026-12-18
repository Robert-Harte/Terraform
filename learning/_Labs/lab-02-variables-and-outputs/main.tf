resource "docker_network" "lab2_net" {
  name = "lab2-net-${var.environment}"
}

resource "docker_image" "nginx" {
  name = "nginx:latest"
}

resource "docker_container" "nginx" {
  name  = "lab2-web-${var.environment}"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.web_port
  }

  networks_advanced {
    name = docker_network.lab2-net.name
  }
}

resource "docker_image" "busybox" {
  name = "busybox:latest"
}

resource "docker_container" "busybox" {
  name    = "lab2-client-${var.environment}"
  image   = docker_image.busybox.image_id
  command = ["sleep", tostring(var.busybox_sleep)]

  networks_advanced {
    name = docker_network.lab2-net.name
  }

}
