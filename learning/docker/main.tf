provider "docker" {}

resource "docker_image" "nginx" {
  name         = "nginx:latest" # Define the image to pulled from docker hub. 
  keep_locally = false
}

resource "docker_image" "apache" {
  name         = "httpd:latest" # Define the image to pulled from docker hub. 
  keep_locally = false
}

# This is details of the container itself. First name is the type of resource, e.g. docker_container, and the second name is the name of the resource, e.g. nginx. This is used to reference the resource in other parts of the configuration.
resource "docker_container" "nginx" {
  image = docker_image.nginx.image_id # Use the image specified in the 'resource' section. 
  name = var.container_name # The name of the docker container itself. This is set to the value of the variable defined in variables.tf.
  ports {
    internal = 80
    external = 8080
  }
}

resource "docker_container" "apache" {
  image = docker_image.apache.image_id # Use the image specified in the 'resource' section. 
  name  = "tutorial-apache" # The name of the docker container itself.
  ports {
    internal = 80
    external = 8081
  }
}