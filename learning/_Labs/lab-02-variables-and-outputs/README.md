# Lab 2 – Variables, outputs and references

**Goal:** make Lab 1 reusable with input variables, connect two containers on a Docker network, and print useful values as outputs.

**Objectives practised:** 3d (reading plans), 4b (references between blocks), 4c (variables and outputs), 4f (implicit dependencies).

## Task

1. Organise the code by function: `provider.tf`, `variables.tf`, `main.tf` and `outputs.tf`.
2. In `variables.tf`, declare:
   - `web_port` (number, default `8081`);
   - `environment` (string, default `"dev"`).
3. In `main.tf`:
   - create a `docker_network` named `lab2-net-<environment>`;
   - create an nginx container named `lab2-web-<environment>` on that network, published on `var.web_port`;
   - create a second container from the `busybox` image, named `lab2-client-<environment>`, on the same
     network, which runs `sleep 3600` so it stays up.
4. In `outputs.tf`, output the web URL (`http://localhost:<port>`), the network name and the web container's name.
5. `apply`, then test that the client can reach the web server over the network:
   `docker exec lab2-client-dev wget -qO- http://lab2-web-dev`
6. Change the environment without editing any file:
   `terraform apply -var="environment=test" -var="web_port=8082"`. Read the plan carefully before typing `yes`.
7. Run `terraform output` and `terraform output -raw web_url`.
8. Create `terraform.tfvars` that sets the same `environment` and `web_port` as step 6, then run
   `terraform plan` with **no** `-var` flags. It should say `No changes`.
9. Run `TF_VAR_web_port=8083 terraform plan`. Which value wins, the environment variable or
   `terraform.tfvars`?
10. `terraform destroy`. The `terraform.tfvars` values are used, so no `-var` is needed.

## Hints

- Build names with string interpolation: `"lab2-web-${var.environment}"`.
- Attach a container to a network with a nested `networks_advanced { name = docker_network.lab.id }` block.
- The busybox container needs `command = ["sleep", "3600"]`.

## Checks

- The `wget` command in step 5 prints the nginx welcome HTML.
- In step 6, the plan **replaces** resources instead of updating them in place. Find the `# forces replacement` markers.
- `terraform output` lists all three outputs.

## Questions to answer

1. What is the full address of the network resource you wrote, and how do other blocks refer to it?
2. Why did changing `environment` cause a replacement, not an in-place update?
3. Where else could you set `environment` instead of `-var`, and in what order of precedence are they applied?

<details>
<summary>Solution</summary>

**provider.tf**: same as Lab 1.

**variables.tf**

```hcl
variable "web_port" {
  description = "Host port for the nginx container"
  type        = number
  default     = 8081
}

variable "environment" {
  description = "Environment name used in resource names"
  type        = string
  default     = "dev"
}
```

**main.tf**

```hcl
resource "docker_network" "lab" {
  name = "lab2-net-${var.environment}"
}

resource "docker_image" "nginx" {
  name = "nginx:latest"
}

resource "docker_image" "busybox" {
  name = "busybox:latest"
}

resource "docker_container" "web" {
  name  = "lab2-web-${var.environment}"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.web_port
  }

  networks_advanced {
    name = docker_network.lab.id
  }
}

resource "docker_container" "client" {
  name    = "lab2-client-${var.environment}"
  image   = docker_image.busybox.image_id
  command = ["sleep", "3600"]

  networks_advanced {
    name = docker_network.lab.id
  }
}
```

**outputs.tf**

```hcl
output "web_url" {
  value = "http://localhost:${var.web_port}"
}

output "network_name" {
  value = docker_network.lab.name
}

output "web_container_name" {
  value = docker_container.web.name
}
```

**Answers**

1. `docker_network.lab`. Other blocks use its attributes, such as `docker_network.lab.id`.
2. A container's or network's name can't be changed on an existing object, so the provider marks
   it as forcing replacement: destroy the old one, create a new one.
3. In a `TF_VAR_environment` environment variable, a `terraform.tfvars` file, a `*.auto.tfvars` file
   or a `-var-file` argument. From lowest to highest precedence: default → `TF_VAR_` environment
   variables → `terraform.tfvars` → `terraform.tfvars.json` → `*.auto.tfvars` (alphabetical) →
   `-var` and `-var-file` (in command-line order). So in step 9, `terraform.tfvars` wins over `TF_VAR_web_port`.

</details>
