provider "docker" {
    host = "unix:///var/run/docker.sock" # This specifies the Docker host to connect to. In this case, it is using the Unix socket for Docker communication.
}

resource "docker_image" "ubuntu" {
    name         = "ubuntu:latest" # This specifies the name of the Docker image to pull. In this case, it is pulling the latest version of the Ubuntu image.
    keep_locally = false # This indicates whether to keep the image locally after it has been pulled. Setting it to false means the image will not be kept locally.
}

resource "docker_container" "ubuntu_container" {
    name  = "ubuntu_container" # This specifies the name of the Docker container to create. In this case, it is named "ubuntu_container".
    image = docker_image.ubuntu.latest # This specifies the Docker image to use for the container. It uses the latest version of the Ubuntu image pulled earlier.
    restart = "unless-stopped" # This specifies the restart policy for the container. It will restart unless it is explicitly stopped.
}