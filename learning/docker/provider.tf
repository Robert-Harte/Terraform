terraform {
  # Define the required providers and their versions
  required_providers {
    # Docker provider for managing Docker resources
    docker = {
      source  = "kreuzwerker/docker" # This specifies the source of the Docker provider, which is the "kreuzwerker/docker" provider. It indicates that Terraform should use this provider to manage Docker resources.
      version = "~> 4.2.0"           # Optional. Specify the version of the Docker provider to use. This states the version should be 4.2.0 or higher, but less than 5.0.0.
    }
  }
}