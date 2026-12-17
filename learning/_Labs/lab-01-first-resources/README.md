# Lab 1 – First resources and the core workflow

**Goal:** run an nginx web server in Docker using Terraform, and go through `init`, `plan`, `apply` and `destroy`.

**Objectives practised:** 1a–1b (IaC, declarative), 2a, 2b, 2d (providers and state), 3a, 3b, 3d–3f (the core workflow).

## Task

1. Create these files in this folder:

   | File | Contents |
   |---|---|
   | `provider.tf` | a `terraform` block requiring `kreuzwerker/docker` `~> 4.0`, and the `provider "docker"` block with the pinned host |
   | `main.tf` | a `docker_image` resource that pulls `nginx:latest`, and a `docker_container` resource named `lab1-nginx` that uses it and maps container port 80 to host port 8080 |

2. Run `terraform init`. Look at what it created: the `.terraform/` folder and `.terraform.lock.hcl`.
3. Run `terraform plan`. Count how many resources it will add.
4. Run `terraform apply` and confirm with `yes`.
5. Open <http://localhost:8080>; you should see the nginx welcome page.
6. Run `terraform state list` and `terraform state show docker_container.web`.
7. Run `terraform destroy`.

## Hints

- The container's `image` argument should **reference** the image resource, not repeat the string
  `"nginx:latest"`. The image resource exposes an attribute called `image_id`.
- Ports go in a nested `ports { ... }` block with `internal` and `external`.

## Checks

- `docker ps` shows `lab1-nginx` after apply, and nothing after destroy.
- The plan in step 3 says `2 to add, 0 to change, 0 to destroy`.
- `terraform.tfstate` appears after apply. Open it and find the container's ID.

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
