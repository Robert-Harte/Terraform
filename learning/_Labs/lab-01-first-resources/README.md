# Lab 1 – First resources and the core workflow

**Goal:** run an nginx web server in Docker using Terraform, and go through `init`, `plan`, `apply` and `destroy`.

**Objectives practised:** 1a–1b (IaC, declarative), 2a, 2b, 2d (providers and state), 3a, 3b, 3d–3f (the core workflow).

## Task

1. Create these files in this folder:

   | File | Contents |
   |---|---|
   | `provider.tf` | the Docker provider (`kreuzwerker/docker`, version 4.x), using the pinned host |
   | `main.tf` | a `docker_image` resource called `nginx` that pulls `nginx:latest`, and a `docker_container` resource called `web` that uses the image, is named `lab1-nginx` in Docker, and maps container port 80 to host port 8080 |

2. Initialise the folder. Look at what appeared.
3. Preview the changes. Count how many resources will be added.
4. Apply the changes.
5. Open <http://localhost:8080>.
6. List the resources in state, then show the full state of the container.
7. Destroy everything.

## Hints

- The container should refer to the image resource rather than repeat `"nginx:latest"`. Look at the
  image resource's attributes in the provider docs.
- Port mappings are a nested block on the container.

## Checks

- `docker ps` shows `lab1-nginx` after apply, and nothing after destroy.
- The plan in step 3 says `2 to add, 0 to change, 0 to destroy`.
- `http://localhost:8080` shows the nginx welcome page.
- A `terraform.tfstate` file appears after apply, and it contains the container's ID.

## Questions to answer

1. What did `init` download, and where did it put it?
2. Why does the plan show the container ID as `(known after apply)`?
3. Which resource did Terraform create first, and how did it know?

<details>
<summary>Solution</summary>

**provider.tf**

```hcl
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
  }
}

provider "docker" {
  host = "unix:///var/run/docker.sock"
}
```

**main.tf**

```hcl
resource "docker_image" "nginx" {
  name         = "nginx:latest"
  keep_locally = false
}

resource "docker_container" "web" {
  name  = "lab1-nginx"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8080
  }
}
```

**Answers**

1. The Docker provider plugin, into `.terraform/providers/`. The lock file records its exact version and checksums.
2. Docker assigns the ID when the container is created, so Terraform can't know it during planning.
3. The image first, because the container references `docker_image.nginx.image_id`. That reference is an implicit dependency.

</details>
