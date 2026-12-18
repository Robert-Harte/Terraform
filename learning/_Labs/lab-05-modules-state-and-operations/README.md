# Lab 5 – Modules, remote state and day-2 operations

**Goal:** take the Lab 4 stack and run it the way a team would. Its state moves to a shared,
locked backend. The apps become a reusable module, alongside a module from the public registry.
Then you look after it: drift, imports, logging and state inspection.

**Objectives practised:** **all of 5** (modules), **all of 6** (state management) and **all of 7**
(maintenance), with 2d and 3 repeated throughout. Together with Lab 4 it covers objectives 1–7.

| Sub-objective | Part |
|---|---|
| 5a–5d Modules | D |
| 6a Local backend | A |
| 6b State locking | C |
| 6c Remote state with a `backend` block | B |
| 6d Drift | E |
| 7a Import | F |
| 7b, 7c Inspecting state and logging | G |

## Layout

```
lab-05-modules-state-and-operations/
├── bootstrap/          # the Postgres container that stores state
└── stack/              # the Lab 4 stack
    └── modules/
        └── web-app/    # your child module
```

## Before you start

- `lab4-vault` is still running and `secret/lab5` exists (see Lab 4's setup).
  `VAULT_ADDR` and `VAULT_TOKEN` are exported.
- Lab 4 is destroyed, so its ports and names are free.

## Task

### Part A – Bootstrap the backend (6a)

1. In `bootstrap/`, create:
   - a `postgres:16-alpine` image;
   - a Docker volume named `lab5-tfstate-data`;
   - a container named `lab5-tfstate` from that image, with `POSTGRES_USER=terraform`,
     `POSTGRES_PASSWORD=terraform` and `POSTGRES_DB=terraform_backend`. Publish port 5432, and keep
     its data (`/var/lib/postgresql/data`) on the volume.
2. Initialise and apply. Where is this configuration's state stored?

### Part B – Move the stack's state into Postgres (6c)

3. Copy your Lab 4 code and variable definitions into `stack/`. Change `lab4` to `lab5` in the names
   and the Vault secret, and use ports 8095 and 8096.
4. Initialise and apply with local state. List what is in state.
5. Store the state in Postgres with the `pg` backend. Keep the connection string out of the code;
   provide it through this environment variable:
   ```bash
   export PG_CONN_STR="postgres://terraform:terraform@localhost:5432/terraform_backend?sslmode=disable"
   ```
6. Move the existing state into the new backend. Then:
   - list the state again;
   - look at the table the state is now kept in:
     `docker exec lab5-tfstate psql -U terraform -d terraform_backend -c 'select id, name from terraform_remote_state.states;'`
   - check what is left in the local state files, then delete them.

### Part C – State locking (6b)

7. Terminal 1: start an apply and leave it waiting at the confirmation prompt.
8. Terminal 2, with the same environment variables: plan. Who holds the lock, and for which operation?
9. Terminal 2: plan again so that it waits up to 60 seconds for the lock. Answer `no` in terminal 1
   within the minute.
10. Find out how to remove a stuck lock, and when that is safe to do. Don't do it to a lock a live run holds.

### Part D – Modules (5a–5d)

11. Create a child module in `stack/modules/web-app/` that runs one web app container. It takes the
    container's name, image ID, host port, network, environment variables and labels as inputs, and
    outputs the container's name and URL.
12. Replace the root module's `app` containers with one call to your module per app. The apps must
    still get the Vault `API_KEY`, start after the database, and refuse duplicate ports.
13. Name everything with the public registry module `cloudposse/label/null`, pinned to exactly
    version `0.25.0`. Use namespace `lab5` and your `environment`, and use its `id` output in place
    of `local.prefix`.
14. Build `app_urls` from the module's output.
15. Initialise and plan. **Target: 0 to add, 0 to change, 0 to destroy**, without touching any container.
16. Apply, then list the state. What are the apps' addresses now?
17. Upgrade the modules and providers, then read `.terraform/modules/modules.json`. Which module
    versions changed, and why?

### Part E – Drift (6d)

18. Delete `lab5-dev-beta` with Docker.
19. Run a refresh-only plan. What does it propose to change, and what doesn't it touch?
20. Bring the app back.

### Part F – Import (7a)

21. Create a container outside Terraform, with no published ports:
    `docker run -d --name lab5-legacy traefik/whoami:latest`
22. Import it into `docker_container.legacy` using an import block. Its ID is
    `docker inspect -f '{{.Id}}' lab5-legacy`.
23. Have Terraform write the resource's configuration into `generated.tf` for you.
24. Read the plan. **Target: 1 to import, 0 to add, 0 to destroy.**
25. Apply, then remove the import block.

### Part G – Inspect state and log (7b, 7c)

26. Use the CLI to:
    - list every resource in state;
    - show the full state of the `beta` app's container;
    - show the whole state in human-readable form;
    - print the raw state JSON. Where did it come from?
27. Write a debug log of a plan to `tf.log`. Look at its size and skim it. Try the most detailed
    level too. Delete the log afterwards.
28. Stop managing the legacy container **without deleting it**. Then confirm that `docker ps` still shows it.

### Part H – Tear down

29. Destroy `stack/`, then `bootstrap/`. Then remove `lab5-legacy` and `lab4-vault` with Docker.
30. Check `docker ps -a`, `docker network ls` and `docker volume ls`.

## Hints

- Backend blocks can't use variables. Look up "partial configuration" and the `pg` backend's
  environment variables.
- Moving state: an option of `terraform init`. Waiting for a lock: an option of `terraform plan`.
  Removing a stuck lock: `terraform force-unlock`.
- A module only sees its own variables.
- A child module declares the providers it needs, but doesn't configure them.
- A `module` block has no `lifecycle`, so a precondition can't go on it.
- Refactoring without replacing: `moved` blocks. They can't use `for_each`, and `from` and `to`
  must both be resources or both be modules.
- The label module's `id` for namespace `lab5` and environment `dev` is `lab5-dev`.
- Upgrading: `terraform init -upgrade`.
- Generated configuration: an option of `terraform plan`. If the plan forces a replacement, you met
  the same problem in docker-multi Step 8.
- Inspecting state: `terraform state` subcommands and `terraform show`.
- Logging: the `TF_LOG` and `TF_LOG_PATH` environment variables.
- Stop managing without deleting: a `removed` block, or `terraform state rm`.

## Checks

- After step 6 the `states` table has one row, and the stack plans `No changes`.
- Step 8 fails with `Error acquiring the state lock`.
- Step 15 shows each app `has moved to` a module address.
- Step 19 proposes no create.
- Step 24 never recreates the container: its uptime in `docker ps` doesn't reset after step 25.
- Step 28 leaves `lab5-legacy` running.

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

**Why there are two root modules:** the backend must exist before any configuration can store state
in it, so it gets its own root module with its own local state. Real teams do the same with an S3
bucket or similar. It uses `postgres:16-alpine` so the two root modules never try to delete the same
image (the stack uses `postgres:17-alpine`).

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
