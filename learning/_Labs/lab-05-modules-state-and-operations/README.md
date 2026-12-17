# Lab 5 – Modules, remote state and day-2 operations

**Goal:** take the Lab 4 stack and run it the way a team would. Its state moves to a shared,
locked backend. The apps become a reusable module, alongside a module from the public registry.
Then you look after it: drift, imports, logging and state inspection.

**Objectives practised:** **all of 5** (modules), **all of 6** (state management) and **all of 7**
(maintenance), with 2d and 3 repeated throughout. Together with Lab 4 it covers objectives 1–7.

| Sub-objective | Where in this lab |
|---|---|
| 5a How modules are sourced | A local path (`./modules/web-app`) and the public registry (`cloudposse/label/null`) |
| 5b Variable scope in modules | The module only sees what you pass in |
| 5c Using modules | `module` blocks, `for_each` on a module, module outputs |
| 5d Module versions | `version = "0.25.0"`, `terraform init -upgrade` |
| 6a Local backend | Part A starts on local state; the bootstrap stays local |
| 6b State locking | Two terminals, `-lock-timeout`, `force-unlock` |
| 6c Remote state with a `backend` block | `backend "pg"`, partial configuration, `init -migrate-state` |
| 6d Drift | `plan -refresh-only`, then reconciling |
| 7a Import | `import` block with `-generate-config-out` |
| 7b Inspecting state with the CLI | `state list`, `state show`, `state pull`, `show`, `state rm` |
| 7c Verbose logging | `TF_LOG`, `TF_LOG_PATH` |

## Layout

```
lab-05-modules-state-and-operations/
├── bootstrap/          # root module 1: the Postgres container that stores state (local state)
└── stack/              # root module 2: the Lab 4 stack (state in Postgres)
    └── modules/
        └── web-app/    # your child module
```

The backend needs to exist before any configuration can store state in it. So it gets its own root
module with its own local state. Real teams do the same with an S3 bucket or similar.

## Before you start

- `lab4-vault` is still running and `secret/lab5` exists (see Lab 4's setup).
  `VAULT_ADDR` and `VAULT_TOKEN` are exported.
- Lab 4 is destroyed, so its ports and names are free.

## Task

### Part A – Bootstrap the backend (6a)

1. In `bootstrap/`, write one configuration with:
   - the Docker provider;
   - a `postgres:16-alpine` image. Use a **different tag** from the stack's `postgres:17-alpine`, so
     the two root modules never try to delete the same image.
   - a volume `lab5-tfstate-data`;
   - a container `lab5-tfstate` with `POSTGRES_USER=terraform`, `POSTGRES_PASSWORD=terraform` and
     `POSTGRES_DB=terraform_backend`. Port 5432 is published, and the volume is mounted at
     `/var/lib/postgresql/data`.
2. `init` and `apply`. This root module keeps the **local backend**: find its `terraform.tfstate`.

### Part B – Move the stack's state into Postgres (6c)

3. Copy your Lab 4 `*.tf` files and `terraform.tfvars` into `stack/`. Then make these changes:
   - `lab4` becomes `lab5` in `locals.tf`, and the Vault secret name becomes `lab5`;
   - the ports become 8095 and 8096.
4. `init` and `apply` with local state first. Run `terraform state list` to see what is there.
5. Add `backend.tf` with an **empty** `backend "pg" {}` block. Give it the connection string through
   the environment, not in the code:
   ```bash
   export PG_CONN_STR="postgres://terraform:terraform@localhost:5432/terraform_backend?sslmode=disable"
   ```
6. Run `terraform init -migrate-state` and answer `yes`. Then:
   - `terraform state list` still works, but the state now comes from Postgres;
   - look at the raw table:
     `docker exec lab5-tfstate psql -U terraform -d terraform_backend -c 'select id, name from terraform_remote_state.states;'`
   - the local `terraform.tfstate` has been emptied. Check that, then delete it and `terraform.tfstate.backup`.

### Part C – State locking (6b)

7. Terminal 1: `terraform apply`, and **leave it at the `Enter a value:` prompt**.
8. Terminal 2 (with the same `export`s): `terraform plan`. Read the lock error: who holds the lock, and
   for which operation?
9. Terminal 2: `terraform plan -lock-timeout=60s`, then answer `no` in terminal 1 within the minute.
10. Read about `terraform force-unlock`, and when it is (and isn't) safe to use. Don't run it on a
    lock that a live run holds.

### Part D – Modules (5a–5d)

11. Create a child module in `stack/modules/web-app/` with:
    - `variables.tf`: `name`, `image_id`, `external_port`, `network_id`, `env` (map, default `{}`)
      and `labels` (map, default `{}`);
    - `main.tf`: **one** `docker_container` named `this`, built from those variables (same ports,
      network, env and labels as Lab 4's app);
    - `outputs.tf`: `name` and `url`;
    - `versions.tf`: a `required_providers` block for Docker. A child module declares its providers
      but never configures them.
12. In the root, replace `resource "docker_container" "app"` with `module "app"`:
    - `for_each = var.apps`;
    - pass every input. The Vault `API_KEY` is merged into `env`;
    - keep `depends_on` on the database;
    - a `module` block has no `lifecycle`, so Lab 4's unique-port `precondition` can't come with it.
      Move that rule into a `validation` block on `var.apps`.
13. Add a public **registry** module for naming: `cloudposse/label/null`, pinned to exactly `0.25.0`,
    with `namespace = "lab5"` and `environment = var.environment`. Use its `id` output in place of
    `local.prefix` everywhere.
14. Make `app_urls` read the module's `url` output.
15. Run `terraform init` (it downloads the registry module), then `plan`. **Target: 0 to add,
    0 to destroy.** If the plan wants to replace the apps, Terraform doesn't know they moved. Fix that
    without touching the containers.
16. `apply`, then run `terraform state list`. Note the new addresses, such as
    `module.app["alpha"].docker_container.this`.
17. Run `terraform init -upgrade` and read `.terraform/modules/modules.json`. Why didn't the label
    module change version?

### Part E – Drift (6d)

18. `docker rm -f lab5-dev-beta`.
19. `terraform plan -refresh-only`: what does it propose to change, and what doesn't it touch?
20. `terraform plan`, then `apply`, to bring the app back.

### Part F – Import (7a)

21. Create a container outside Terraform, with no published ports:
    `docker run -d --name lab5-legacy traefik/whoami:latest`
22. In `imports.tf`, write an `import` block to `docker_container.legacy` with the container's full ID
    (`docker inspect -f '{{.Id}}' lab5-legacy`).
23. Let Terraform write the resource for you: `terraform plan -generate-config-out=generated.tf`.
24. Read the plan. If it says `forces replacement`, find the attribute and stop it from forcing a
    replacement (you met this in docker-multi Step 8). **Target: `1 to import`, 0 to add, 0 to destroy.**
25. `apply`, check `docker ps` (the container's uptime should not have reset), then delete `imports.tf`.

### Part G – Inspect state and log (7b, 7c)

26. Run each of these and note what it is for:
    - `terraform state list`
    - `terraform state show 'module.app["beta"].docker_container.this'`
    - `terraform show`
    - `terraform state pull | head -20`: where did that JSON come from?
27. `TF_LOG=DEBUG TF_LOG_PATH=./tf.log terraform plan`. Look at the file's size and skim it. Then try
    `TF_LOG=TRACE`. Delete the log afterwards, because it can contain secrets.
28. Stop managing the legacy container **without deleting it**: use a `removed` block or `terraform state rm`.
    Delete its configuration, then confirm that `docker ps` still shows it.

### Part H – Tear down

29. Run `terraform destroy` in `stack/` **first**.
30. Then `bootstrap/`: `terraform destroy`. Then `docker rm -f lab5-legacy lab4-vault`.
31. Check `docker ps -a`, `docker network ls` and `docker volume ls`.

## Hints

- `moved` blocks can't use `for_each`, and `from`/`to` must both be resources or both be modules.
  So write one `moved` block per app, from `docker_container.app["alpha"]` to
  `module.app["alpha"].docker_container.this`.
- The label module's `id` for namespace `lab5` and environment `dev` is `lab5-dev`. That's the same
  as your old `local.prefix`, so no container names change.
- A module only sees its own variables. It can't read `var.environment` or `local.common_labels` from
  the root unless you pass them in.
- A `backend` block can't use variables. That's why partial configuration (environment variables, or
  `-backend-config`) is used for anything secret.
- With `import` on the Docker provider, the generated `env` forces a replacement. Ports aren't read
  back on import either, which is why the legacy container in step 21 has none.

## Checks

- After step 6 the `states` table has one row named `default`, and the stack plans `No changes`.
- Step 8 fails with `Error acquiring the state lock` and shows the lock's ID, user and operation.
- Step 15 shows `has moved to module.app[...]` for each app, and `0 to add, 0 to change, 0 to destroy`.
- Step 19 reports that the container `has been deleted` and proposes no create. Step 20 creates it.
- Step 24 ends at `1 to import, 0 to add`. The container is never recreated.
- Step 27 writes thousands of lines with TF_LOG=DEBUG.

## Questions to answer

1. List three ways to source a module and how each is pinned to a version.
2. Why should a module from the registry have an exact version, and when is `~>` acceptable?
3. What problems does a remote backend solve compared with local state, for a team of two or more?
4. Which backends support locking? What happens if a backend doesn't?
5. `moved` block vs `terraform state mv`: which is better for a team, and why?
6. `removed` block vs `terraform state rm`: what's the same, and what's different?
7. What is the difference between `terraform plan -refresh-only` and `terraform apply -refresh-only`?
8. Which `TF_LOG` levels exist, and how do you send the log to a file instead of the terminal?

<details>
<summary>Solution</summary>

**bootstrap/main.tf**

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

resource "docker_image" "postgres" {
  name = "postgres:16-alpine"
}

resource "docker_volume" "state" {
  name = "lab5-tfstate-data"
}

resource "docker_container" "state" {
  name  = "lab5-tfstate"
  image = docker_image.postgres.image_id
  env = [
    "POSTGRES_USER=terraform",
    "POSTGRES_PASSWORD=terraform",
    "POSTGRES_DB=terraform_backend",
  ]

  ports {
    internal = 5432
    external = 5432
  }

  volumes {
    volume_name    = docker_volume.state.name
    container_path = "/var/lib/postgresql/data"
  }
}
```

**stack/backend.tf**

```hcl
terraform {
  # Partial configuration: the connection string comes from the PG_CONN_STR
  # environment variable, so the password isn't written in the code.
  backend "pg" {}
}
```

**stack/label.tf**

```hcl
module "label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  namespace   = "lab5"
  environment = var.environment
}
```

**stack/modules/web-app/versions.tf**

```hcl
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
  }
}
```

**stack/modules/web-app/variables.tf**

```hcl
variable "name" {
  description = "Container name"
  type        = string
}

variable "image_id" {
  description = "ID of an image that already exists locally"
  type        = string
}

variable "external_port" {
  description = "Host port mapped to the container's port 80"
  type        = number
}

variable "network_id" {
  description = "Network to attach the container to"
  type        = string
}

variable "env" {
  description = "Environment variables, as a map"
  type        = map(string)
  default     = {}
}

variable "labels" {
  description = "Docker labels to put on the container"
  type        = map(string)
  default     = {}
}
```

**stack/modules/web-app/main.tf**

```hcl
resource "docker_container" "this" {
  name  = var.name
  image = var.image_id
  env   = [for k, v in var.env : "${k}=${v}"]

  ports {
    internal = 80
    external = var.external_port
  }

  networks_advanced {
    name = var.network_id
  }

  dynamic "labels" {
    for_each = var.labels
    content {
      label = labels.key
      value = labels.value
    }
  }
}
```

**stack/modules/web-app/outputs.tf**

```hcl
output "name" {
  value = docker_container.this.name
}

output "url" {
  value = "http://localhost:${var.external_port}"
}
```

**stack/main.tf**: the network and database now use `module.label.id`, and the app resource
becomes a module call with `moved` blocks. The images and password are unchanged from Lab 4.

```hcl
resource "docker_network" "stack" {
  name = "${module.label.id}-net"
  # ipam_config unchanged
}

resource "docker_container" "db" {
  name = "${module.label.id}-db"
  # everything else unchanged
}

module "app" {
  source   = "./modules/web-app"
  for_each = var.apps

  name          = "${module.label.id}-${each.key}"
  image_id      = docker_image.this[each.value.image].image_id
  external_port = each.value.port
  network_id    = docker_network.stack.id
  env           = merge(each.value.env, { API_KEY = data.vault_kv_secret_v2.app.data["api_key"] })
  labels        = merge(local.common_labels, { app = each.key })

  # depends_on works on a whole module too.
  depends_on = [docker_container.db]
}

# moved blocks can't use for_each, so there is one per app.
moved {
  from = docker_container.app["alpha"]
  to   = module.app["alpha"].docker_container.this
}

moved {
  from = docker_container.app["beta"]
  to   = module.app["beta"].docker_container.this
}
```

**stack/variables.tf**: the unique-port rule, moved from the old precondition into `var.apps`:

```hcl
  validation {
    condition     = length(distinct([for app in var.apps : app.port])) == length(var.apps)
    error_message = "Every app needs its own host port."
  }
```

**stack/outputs.tf** (only `app_urls` changes)

```hcl
output "app_urls" {
  description = "URL of each app"
  value       = { for name, app in module.app : name => app.url }
}
```

**stack/imports.tf** (temporary)

```hcl
import {
  to = docker_container.legacy
  id = "<full container ID>"
}
```

**stack/generated.tf**: keep what `-generate-config-out` wrote, and add:

```hcl
  lifecycle {
    ignore_changes = [env]
  }
```

**Step 28:**

```hcl
removed {
  from = docker_container.legacy

  lifecycle {
    destroy = false
  }
}
```

**Answers**

1. A local path (`./modules/x`), which has no version and is always the code on disk. The registry
   (`namespace/name/provider`), pinned with `version = "..."`. A Git URL
   (`git::https://...?ref=v1.2.0`), pinned with `?ref=` set to a tag or commit. The `version` argument
   only works for registry sources.
2. A new module version can change resources and cause replacements, so an exact pin makes plans
   repeatable. `~>` is acceptable for patch updates of a module you trust. You still review the plan
   after `init -upgrade`.
3. Everyone shares one source of truth instead of copies on laptops. It also gives locking (no
   simultaneous applies), encryption at rest and access control for the secrets inside, history or
   versioning, and it isn't lost with one laptop.
4. Many do: `pg`, `s3` (with `use_lockfile = true`), `azurerm`, `gcs`, `consul` and HCP Terraform.
   The local backend locks with a file lock on the same machine. Without locking, two applies can run
   at once and corrupt or overwrite the state.
5. The `moved` block. It's in code, reviewed and applied by everyone's next plan. `state mv` is a
   one-off manual change that teammates and CI never see.
6. Both stop Terraform managing the object without destroying it. The `removed` block is declarative,
   reviewed and shows in the plan. `state rm` acts on the state immediately, with no plan or review.
7. `plan -refresh-only` only **shows** how the real world differs from state. `apply -refresh-only`
   **writes** those differences into state. Neither changes the infrastructure.
8. `TRACE`, `DEBUG`, `INFO`, `WARN` and `ERROR`. `TF_LOG_CORE` and `TF_LOG_PROVIDER` split Terraform's
   own log from the providers'. Set `TF_LOG_PATH=./file.log` to write to a file.

</details>
