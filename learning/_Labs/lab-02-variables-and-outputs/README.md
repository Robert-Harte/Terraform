# Lab 2 – Variables, outputs and references

**Goal:** make Lab 1 reusable with input variables, connect two containers on a Docker network, and print useful values as outputs.

**Objectives practised:** 3d (reading plans), 4b (references between blocks), 4c (variables and outputs), 4f (implicit dependencies).

## Task

1. Split the code into `provider.tf`, `variables.tf`, `main.tf` and `outputs.tf`.
2. Declare two variables:
   - `web_port`: a number, default `8081`;
   - `environment`: a string, default `"dev"`.
3. Create:
   - a Docker network named `lab2-net-<environment>`;
   - an nginx container named `lab2-web-<environment>`, on that network, published on `web_port`;
   - a `busybox` container named `lab2-client-<environment>`, on the same network, that stays running
     for an hour.
4. Output the web URL (`http://localhost:<port>`), the network's name and the web container's name.
5. Apply, then test that the client can reach the web server over the network:
   `docker exec lab2-client-dev wget -qO- http://lab2-web-dev`
6. Without editing any file, apply again with `environment` set to `test` and `web_port` set to `8082`.
   Read the plan before you confirm.
7. Show all the outputs, then only the web URL as plain text.
8. Put the step 6 values in a variable definitions file, and plan with no values on the command line.
9. Set `web_port` to `8083` with an environment variable, and plan again. Which value is used?
10. Destroy everything.

## Hints

- Names can include a variable with string interpolation.
- A container joins a custom network through a nested block. Look for "networks" in the
  `docker_container` docs.
- A busybox container exits straight away unless you give it a command to run.
- Look up the `-var` flag, `terraform.tfvars` and the `TF_VAR_` prefix.

## Checks

- The `wget` command in step 5 prints the nginx welcome HTML.
- The plan in step 6 includes `# forces replacement` markers.
- Step 7 lists all three outputs, then prints the URL with no quotes.
- Step 8 reports `No changes`.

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
