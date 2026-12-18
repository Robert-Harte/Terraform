# Lab 4 – Configuration in depth: a multi-provider app stack

**Goal:** build a small app stack (a database and several web apps) from one variable. The stack uses
four providers, reads a secret from Vault, and guards itself with validation, preconditions,
postconditions and a check block.

**Objectives practised:** 1 (IaC, service-agnostic workflows), 2 (multiple providers, versioning,
state), 3 (the full workflow, including saved plans), and **all of 4** (configuration).
Lab 5 continues from this lab's code.

| Sub-objective | Part |
|---|---|
| 1a–1c IaC and multi-provider workflows | A, questions 1–2 |
| 2a–2c Providers and versions | A |
| 2d State | E |
| 3a–3g The workflow | E |
| 4a `resource` vs `data` | C |
| 4b References | C |
| 4c Variables and outputs | B, D |
| 4d Complex types | B |
| 4e Expressions and functions | C, D |
| 4f Dependencies | C |
| 4g Custom conditions | B–D |
| 4h Sensitive data and Vault | C–E |

## Setup: start a Vault dev server

```bash
docker run -d --name lab4-vault -p 8200:8200 -e VAULT_DEV_ROOT_TOKEN_ID=root hashicorp/vault:latest
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root lab4-vault \
  vault kv put secret/lab4 api_key=s3cr3t-from-vault
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root lab4-vault \
  vault kv put secret/lab5 api_key=s3cr3t-from-vault   # used in Lab 5

export VAULT_ADDR=http://127.0.0.1:8200
export VAULT_TOKEN=root
```

Dev mode is for labs only. Leave `lab4-vault` running until you finish Lab 5.

## Task

### Part A – Providers and versions

1. Require Terraform 1.12 or newer, and four providers: `kreuzwerker/docker` 4.x, `hashicorp/random`
   3.6 or newer within 3.x, `hashicorp/vault` 5.x and `hashicorp/http` 3.4 or newer within 3.x.
2. Configure the Docker provider with the pinned host. Configure the Vault provider through the
   `VAULT_ADDR` and `VAULT_TOKEN` environment variables only, with nothing in the code.
3. Initialise. Find the exact version installed for each provider, and list the providers the
   configuration needs.

### Part B – Variables with complex types

4. Declare three variables:
   - `environment`: a string, default `"dev"`, that only accepts `dev`, `test` or `prod`;
   - `network_cidr`: a string, default `"172.30.0.0/16"`, that only accepts a valid CIDR range;
   - `apps`: a map of apps. Each app has an `image` (string), a `port` (number) and an optional `env`
     (a map of strings, empty if not set). No default.
5. In a variable definitions file, set two apps: `alpha` on port 8091 and `beta` on port 8092. Both use
   `traefik/whoami:latest`. `beta` sets the environment variable `WHOAMI_NAME` to `beta`.

### Part C – Locals, data sources and resources

6. Define local values:
   - `prefix`: `lab4-<environment>`;
   - `subnet`: a /24 range carved from `network_cidr`;
   - `common_labels`: `project`, `environment` and `managed_by`;
   - `images`: every distinct image the apps use, plus `postgres:17-alpine`.
7. Read, without managing:
   - each image's digest from the Docker registry;
   - the secret at `secret/lab4` in Vault.
8. Create:
   - a network named `<prefix>-net`, using your subnet, with the subnet's first host address as its gateway;
   - an image resource for each image, which pulls again whenever the registry digest changes. Fail the
     run if a pulled image's ID doesn't start with `sha256:`;
   - a random 20-character database password with no special characters;
   - a `db` container from `postgres:17-alpine`, on the network, labelled with `common_labels`, with
     `POSTGRES_PASSWORD` set to the random password;
   - an `app` container for each app, named `<prefix>-<app name>`, on the network, with container port
     80 published on the app's port. Label it with `common_labels` plus `app = <app name>`. Give it the
     app's `env` values plus `API_KEY` set to the Vault secret.
9. The apps must start after the database, although nothing in them refers to it.
10. Stop the run if two apps use the same host port.

### Part D – Outputs and a check

11. Output a map of each app's name to its URL, the network's subnet, and the database password
    (hidden in normal output).
12. Add a check that calls the first app's URL and warns if it doesn't answer with HTTP 200.

### Part E – Run it

13. Check the formatting, then validate.
14. Save the plan to a file, then apply exactly that saved plan.
15. Test it:
    - `curl localhost:8091` and `curl localhost:8092`
    - `docker inspect lab4-dev-alpha --format '{{.Config.Env}}'`
16. Show the outputs. Then print only the database password.
17. Search `terraform.tfstate` for `s3cr3t`. What do you find?
18. Break things on purpose and read each result:
    - plan with `environment` set to `qa`;
    - give both apps port 8091 and plan (put it back afterwards);
    - stop `lab4-dev-alpha` with Docker and plan, then apply.
19. Upgrade the providers as far as the constraints allow, and compare the lock file.
20. Destroy everything. Leave the `lab4-vault` container running for Lab 5.

## Hints

- Version constraints: look up the `~>` operator.
- Variable rules: `validation` blocks, `contains()`, `can()` and `cidrhost()`.
- Object types with optional attributes: `optional()`.
- Subnets: `cidrsubnet()` and `cidrhost()`.
- A set of distinct values: `toset()`, and joining lists with `concat()`.
- Registry digests: a `docker_registry_image` data source, and the `pull_triggers` argument of `docker_image`.
- Vault: the `vault_kv_secret_v2` data source.
- Turning a map into `KEY=value` strings: a `for` expression.
- Labels from a map: a `dynamic` block.
- Run order without a reference: `depends_on`.
- Stopping a run: `precondition` and `postcondition` in a `lifecycle` block. Warning only: a `check`
  block, with the `http` data source.
- A data source inside a `check` block can't use `count` or `for_each`.
- Hidden outputs: `sensitive`. Saved plans: the `-out` option. Upgrades: `terraform init -upgrade`.
- `init` warns that the Vault data source is deprecated. Keep it for this lab.

## Checks

- The first plan adds **7** resources.
- Step 14 doesn't ask for confirmation.
- `curl localhost:8092` shows `Name: beta`.
- `terraform output` shows `db_password = <sensitive>`.
- Each step-18 run names the rule that caught the problem.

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

**Why Vault runs outside this configuration:** Terraform must be able to reach a provider's endpoint
before it plans anything, so a provider shouldn't depend on a resource in the same configuration.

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
