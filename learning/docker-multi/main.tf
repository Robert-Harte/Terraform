provider "docker" {
  host = "unix:///var/run/docker.sock" # This specifies the Docker host to connect to. In this case, it is using the Unix socket for Docker.
}
resource "docker_network" "network" {
  name = "main"
}