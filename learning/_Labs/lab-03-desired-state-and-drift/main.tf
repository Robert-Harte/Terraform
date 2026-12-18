resource "docker_image" "nginx" {
  name = "nginx:latest"
}

resource "docker_container" "web" {
  image = docker_image.nginx.image_id
  name  = "lab3-nginx"

  ports {
    internal = 80
    external = 8083
  }

  env = [
    "LAB=3"
  ]

}
