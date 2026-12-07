terraform {
    # Define the required providers and their versions
    required_providers {
        # Docker provider for managing Docker resources
        docker = {
            source = "kreuzwerker/docker"
            version = "~> 4.2.0" # Specify the version of the Docker provider to use. This states the version should be 4.2.0 or higher, but less than 5.0.0.
        }
    }

    # Version of Terraform required to run this configuration
    required_version = "=> 1.7" # This specifies that the configuration requires Terraform version 1.7 or higher to run.
    
}