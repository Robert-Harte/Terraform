# Lab 4 – Configuration in depth: a multi-provider app stack

**Goal:** build a small app stack (a database and several web apps) from one variable. The stack uses
four providers, reads a secret from Vault, and guards itself with validation, preconditions,
postconditions and a check block.

**Objectives practised:** 1 (IaC, service-agnostic workflows), 2 (multiple providers, versioning,
state), 3 (the full workflow, including saved plans), and **all of 4** (configuration).
Lab 5 continues from this lab's code.

| Sub-objective | Where in this lab |
|---|---|
| 1a, 1b, 1c IaC and multi-provider workflows | Questions 1–2; four providers in one configuration |
| 2a Install and version providers | `required_version`, `required_providers`, lock file, `init -upgrade` |
| 2b, 2c How providers are used; multiple providers | Docker, Random, Vault and HTTP providers |
| 2d State | Finding the secret in `terraform.tfstate` |
| 3a–3g The workflow | `fmt`, `validate`, `plan -out`, `apply <planfile>`, `destroy` |
| 4a `resource` vs `data` | `docker_registry_image`, `vault_kv_secret_v2` and `http` data sources |
| 4b Cross-resource references | Images, network and password passed between resources |
| 4c Variables and outputs | `terraform.tfvars`, map and sensitive outputs |
| 4d Complex types | `map(object({...}))` with `optional()` |
| 4e Expressions and functions | `for` expressions, `cidrsubnet`, `cidrhost`, `merge`, `concat`, `distinct`, `toset` |
| 4f Dependencies | Implicit references, plus `depends_on` |
| 4g Custom conditions | Variable `validation`, `precondition`, `postcondition`, `check` |
| 4h Sensitive data and Vault | `sensitive`, `random_password`, Vault secret |

## Setup: start a Vault dev server

Vault runs **outside** this configuration, because Terraform must be able to reach a provider's
endpoint before it plans anything. A provider shouldn't depend on a resource in the same configuration.

```bash
docker run -d --name lab4-vault -p 8200:8200 -e VAULT_DEV_ROOT_TOKEN_ID=root hashicorp/vault:latest
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root lab4-vault \
  vault kv put secret/lab4 api_key=s3cr3t-from-vault
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root lab4-vault \
  vault kv put secret/lab5 api_key=s3cr3t-from-vault   # used in Lab 5

export VAULT_ADDR=http://127.0.0.1:8200
export VAULT_TOKEN=root
```

Dev mode keeps everything in memory and uses a fixed root token. That's fine for a lab and never
acceptable anywhere real. Leave `lab4-vault` running until you finish Lab 5.

## Task

### Part A – Providers and versions

1. Create `versions.tf` with:
   - `required_version` of at least 1.12, which is the version the exam tests;
   - four providers: `kreuzwerker/docker` `~> 4.0`, `hashicorp/random` `~> 3.6`,
     `hashicorp/vault` `~> 5.0` and `hashicorp/http` `~> 3.4`.
2. Create `providers.tf`: the Docker provider with the pinned host, and an **empty** `provider "vault" {}`.
   It reads `VAULT_ADDR` and `VAULT_TOKEN` from the environment.
3. Run `terraform init`. Open `.terraform.lock.hcl` and note the exact version chosen for each provider.
   Then run `terraform providers`.

### Part B – Variables with complex types

4. In `variables.tf`, declare:
   - `environment`: a string, default `"dev"`. **Validation:** it must be one of `dev`, `test` or `prod`.
   - `network_cidr`: a string, default `"172.30.0.0/16"`. **Validation:** it must be a valid CIDR
     (hint: `can()`).
   - `apps`: a **map of objects** with `image` (string), `port` (number), and `env` (a map of strings,
     **optional**, defaulting to `{}`). No default.
5. Set `apps` in `terraform.tfvars`: two apps, `alpha` on port 8091 and `beta` on port 8092. Both use
   `traefik/whoami:latest`, and `beta` sets `env = { WHOAMI_NAME = "beta" }`.

### Part C – Locals, data sources and resources

6. In `locals.tf`:
   - `prefix`: `lab4-<environment>`.
   - `subnet`: a /24 carved from `network_cidr` with `cidrsubnet()`.
   - `common_labels`: a map with `project`, `environment` and `managed_by`.
   - `images`: a **set** of every distinct image the apps use, plus `postgres:17-alpine`.
7. In `data.tf`:
   - a `docker_registry_image` data source for each image in `local.images`;
   - a `vault_kv_secret_v2` data source that reads `secret/lab4`.
8. In `main.tf`:
   - a `docker_network` named `<prefix>-net`, with an `ipam_config` using your subnet. The gateway
     is the subnet's first host address.
   - a `docker_image` for each image. Use `pull_triggers` with the registry digest, so a new upstream
     image is pulled automatically. Add a **postcondition** that the pulled `image_id` starts with `sha256:`.
   - a `random_password` for the database (20 characters, no special characters).
   - a `docker_container` `db` from `postgres:17-alpine`, with `POSTGRES_PASSWORD` set from the
     random password, on the network, and with `common_labels` added by a `dynamic "labels"` block.
   - a `docker_container` `app` with `for_each = var.apps`:
     - **name:** `<prefix>-<app name>`;
     - **ports:** container 80 to the app's `port`;
     - **network:** the stack's network;
     - **labels:** `common_labels` plus `app = <name>`;
     - **env:** the app's `env` map turned into `KEY=value` strings, plus `API_KEY=<the Vault secret>`.
9. The apps never reference the database, but they must start after it. Make that explicit.
10. Add a **precondition** to the apps: every app must use a different host port.

### Part D – Outputs and a check

11. In `outputs.tf`: `app_urls` (a map of app name to URL, built with a `for` expression),
    `network_subnet`, and `db_password` marked **sensitive**.
12. In `checks.tf`: a `check` block with a scoped `http` data source that calls the first app's URL.
    It asserts that the status code is 200.

### Part E – Run it

13. `terraform fmt -check`, then `terraform validate`.
14. Save the plan: `terraform plan -out=tfplan`. Then apply exactly that plan: `terraform apply tfplan`.
    Notice that there's no confirmation prompt.
15. Test it:
    - `curl localhost:8091` and `curl localhost:8092`. The second one shows `Name: beta`.
    - `docker inspect lab4-dev-alpha --format '{{.Config.Env}}'`
16. Run `terraform output`, then `terraform output -raw db_password`.
17. Search the state for the secret: `grep s3cr3t terraform.tfstate`. What do you find?
18. Break things on purpose and read each error:
    - `terraform plan -var environment=qa`
    - give both apps port 8091 in `terraform.tfvars`, then `plan` (put it back afterwards)
    - `docker stop lab4-dev-alpha`, then `plan`. Watch the check block's warning, then `apply`
      to bring the app back.
19. Run `terraform init -upgrade` and compare the lock file. Did anything change?
20. `terraform destroy` (leave the `lab4-vault` container running for Lab 5).

## Hints

- Turning a map into `KEY=value` strings: `[for k, v in each.value.env : "${k}=${v}"]`, then join two
  lists with `concat()`.
- Unique ports: compare `length(distinct([...ports...]))` with `length(var.apps)`.
- `pull_triggers` takes a list. Index the data source with the image name:
  `data.docker_registry_image.this[each.value].sha256_digest`.
- The Vault data source exposes the secret as a map: `.data["api_key"]`.
- A **scoped data source inside a `check` block can't use `count` or `for_each`**. That's why the task
  checks only the first app. `values(var.apps)[0]` gets it.
- `init` will warn that the Vault data source is **deprecated** in favour of an *ephemeral* resource.
  Keep the data source for this lab: an ephemeral value can't be put into a container's `env`. The
  warning is part of the lesson, so see question 5.

## Checks

- The first plan adds **7** resources: the network, 2 images, the password, the database and 2 apps.
- Step 14 applies without asking for confirmation.
- `terraform output` shows `db_password = <sensitive>`, and `-raw` prints it.
- The plan shows `env` as `(sensitive value)` because the Vault value is sensitive. But step 17 finds
  the secret in plain text in the state.
- Each step-18 error names the validation, precondition or check that caught it.

## Questions to answer

1. This configuration uses four providers from different vendors. How does that show Terraform's
   "service-agnostic" workflow, and what would change if the stack moved to AWS?
2. Name three advantages of defining this stack in code instead of with `docker run` commands.
3. What is the difference between a `resource` block and a `data` block?
4. When would you use `depends_on` rather than relying on a reference? Why is it the last resort?
5. `sensitive = true` hides a value in the CLI output. Why isn't that enough to protect a secret, and
   what do ephemeral resources and write-only arguments (Terraform 1.10+) change?
6. Variable `validation`, `precondition`, `postcondition` and `check`: when does each one run, and
   which of them stop an apply?
7. What does the `~>` in `~> 3.6` allow, and what does the lock file add on top of the constraint?

<details>
<summary>Solution</summary>

**versions.tf**

```hcl
terraform {
  required_version = ">= 1.12"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.0"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.4"
    }
  }
}
```

**providers.tf**

```hcl
provider "docker" {
  host = "unix:///var/run/docker.sock"
}

# Address and token come from the VAULT_ADDR and VAULT_TOKEN environment variables.
provider "vault" {}
```

**variables.tf**

```hcl
variable "environment" {
  description = "Environment name, used in every resource name"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "environment must be dev, test or prod."
  }
}

variable "network_cidr" {
  description = "Address range the stack's network is carved from"
  type        = string
  default     = "172.30.0.0/16"

  validation {
    condition     = can(cidrhost(var.network_cidr, 0))
    error_message = "network_cidr must be a valid CIDR range, such as 172.30.0.0/16."
  }
}

variable "apps" {
  description = "Web apps to run, keyed by app name"
  type = map(object({
    image = string
    port  = number
    env   = optional(map(string), {})
  }))
}
```

**terraform.tfvars**

```hcl
apps = {
  alpha = {
    image = "traefik/whoami:latest"
    port  = 8091
  }
  beta = {
    image = "traefik/whoami:latest"
    port  = 8092
    env   = { WHOAMI_NAME = "beta" }
  }
}
```

**locals.tf**

```hcl
locals {
  prefix = "lab4-${var.environment}"
  subnet = cidrsubnet(var.network_cidr, 8, 10)

  common_labels = {
    project     = "lab4"
    environment = var.environment
    managed_by  = "terraform"
  }

  images = toset(concat([for app in var.apps : app.image], ["postgres:17-alpine"]))
}
```

**data.tf**

```hcl
data "docker_registry_image" "this" {
  for_each = local.images
  name     = each.value
}

data "vault_kv_secret_v2" "app" {
  mount = "secret"
  name  = "lab4"
}
```

**main.tf**

```hcl
resource "docker_network" "stack" {
  name = "${local.prefix}-net"

  ipam_config {
    subnet  = local.subnet
    gateway = cidrhost(local.subnet, 1)
  }
}

resource "docker_image" "this" {
  for_each      = local.images
  name          = each.value
  pull_triggers = [data.docker_registry_image.this[each.value].sha256_digest]

  lifecycle {
    postcondition {
      condition     = startswith(self.image_id, "sha256:")
      error_message = "Image ${each.value} did not pull correctly."
    }
  }
}

resource "random_password" "db" {
  length  = 20
  special = false
}

resource "docker_container" "db" {
  name  = "${local.prefix}-db"
  image = docker_image.this["postgres:17-alpine"].image_id
  env   = ["POSTGRES_PASSWORD=${random_password.db.result}"]

  networks_advanced {
    name = docker_network.stack.id
  }

  dynamic "labels" {
    for_each = local.common_labels
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_container" "app" {
  for_each = var.apps

  name  = "${local.prefix}-${each.key}"
  image = docker_image.this[each.value.image].image_id
  env = concat(
    [for k, v in each.value.env : "${k}=${v}"],
    ["API_KEY=${data.vault_kv_secret_v2.app.data["api_key"]}"],
  )

  ports {
    internal = 80
    external = each.value.port
  }

  networks_advanced {
    name = docker_network.stack.id
  }

  dynamic "labels" {
    for_each = merge(local.common_labels, { app = each.key })
    content {
      label = labels.key
      value = labels.value
    }
  }

  # The apps don't reference the database, so Terraform can't see that it must exist first.
  depends_on = [docker_container.db]

  lifecycle {
    precondition {
      condition     = length(distinct([for app in var.apps : app.port])) == length(var.apps)
      error_message = "Every app needs its own host port."
    }
  }
}
```

**checks.tf**

```hcl
# A scoped data source inside a check block can't use count or for_each,
# so this checks the first app only.
check "first_app_responds" {
  data "http" "first_app" {
    url = "http://localhost:${values(var.apps)[0].port}"
  }

  assert {
    condition     = data.http.first_app.status_code == 200
    error_message = "${data.http.first_app.url} answered with HTTP ${data.http.first_app.status_code}."
  }
}
```

**outputs.tf**

```hcl
output "app_urls" {
  description = "URL of each app"
  value       = { for name, app in var.apps : name => "http://localhost:${app.port}" }
}

output "network_subnet" {
  value = docker_network.stack.ipam_config[*].subnet
}

output "db_password" {
  value     = random_password.db.result
  sensitive = true
}
```

**Answers**

1. The same language, workflow and state handle Docker, a password generator, Vault and an HTTP
   endpoint. Each provider translates for its own API. Moving to AWS means swapping providers and
   resource types (for example ECS instead of `docker_container`). The workflow, variables, conditions
   and modules stay the same.
2. Any three of these: it can be repeated (`dev` and `test` come from the same code); it's version
   controlled and can be reviewed; it's self-documenting; drift can be detected; and it can be
   destroyed and rebuilt reliably.
3. A `resource` is created, updated and destroyed by Terraform. A `data` source only **reads**
   something that already exists, or that something else manages, and exposes it as attributes.
4. Use `depends_on` when a dependency is real but no attribute shows it, such as "the app needs the
   database to be up". It's the last resort because it's coarse: it hides the actual reason and can
   make plans more conservative. A reference is always clearer.
5. The value is still stored in plain text in the state, and in saved plan files. Anyone who can read
   the state can read the secret, so the state must be protected: a remote backend with encryption and
   access control (Lab 5). Ephemeral resources and write-only arguments let a value be used without
   ever being written to state or plan.
6. - **Variable validation:** runs when the variable is evaluated; it fails the plan.
   - **Precondition:** checked before the resource is planned or applied; it stops the run.
   - **Postcondition:** checked after the resource or data source is read or applied; it stops the run.
   - **Check block:** runs at the end of plan and apply, and only produces a **warning**. It never
     blocks.
7. `~> 3.6` allows any 3.x from 3.6 upward, but not 4.0. The lock file records the exact version and
   its checksums, so every `init` installs the same build until you run `terraform init -upgrade`.

</details>
