# Docker Multi-Container Project

The next step after the HashiCorp [Docker get-started tutorial](https://developer.hashicorp.com/terraform/tutorials/docker-get-started).
The tutorial used single, independent containers. This project builds a small stack of
**resources that depend on each other**, so you practise references, dependencies,
`count` / `for_each`, locals, validation and state.

Everything runs locally against Docker, so you don't need a cloud account.

**What you'll build:**

```
                 ┌──────────────── docker network: "app-net" ────────────────┐
  localhost:8000 │  nginx (proxy) ──► whoami-1                                │
                 │                ──► whoami-2                                │
                 │                ──► whoami-3                                │
                 │  nginx mounts a docker_volume for its logs                 │
                 └────────────────────────────────────────────────────────────┘
```

`traefik/whoami` is a tiny web server that replies with its own hostname and IP, so it's easy to
see *which* container answered.

---

## Rules for yourself

- Write the code yourself. Use the docs, not copy-paste.
- After **every** step, run: `terraform fmt` → `terraform validate` → `terraform plan` → `terraform apply`.
- Read the `plan` output before typing `yes`. Predict what it will say *before* you run it.
- Commit after each step that works.

**Docs to keep open:**
- Docker provider: https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs
- Terraform language: https://developer.hashicorp.com/terraform/language

---

## Step 0: Project setup

Create these files in this folder:

| File | Purpose |
|---|---|
| `provider.tf` | `terraform {}` block with `required_providers`, plus the `provider "docker"` block |
| `variables.tf` | input variables |
| `locals.tf` | computed values (Step 5) |
| `main.tf` | resources |
| `outputs.tf` | outputs |
| `.gitignore` | ignore `.terraform/`, `*.tfstate`, `*.tfstate.*` |

**Pin the Docker host this time.** This machine has two Docker engines (native and Docker Desktop),
and leaving `provider "docker" {}` empty is what caused containers to "disappear" earlier.

```hcl
provider "docker" {
  host = "unix:///var/run/docker.sock"
}
```

Run `terraform init`.

**Check:** `terraform validate` succeeds. Commit `.terraform.lock.hcl`, but not `.terraform/`.

---

## Step 1: A network

Create a `docker_network` resource named `app-net`.

**Check:**
- `docker network ls` shows it.
- `terraform state list` shows one resource.
- `terraform state show docker_network.<your_name>` shows its attributes. Find the `id`.

**Concept:** every resource has *arguments* (what you set) and *attributes* (what Terraform
learns after creating it, like `id`). Other resources can reference attributes.

---

## Step 2: One backend container on the network

- Add a `docker_image` for `traefik/whoami:latest`.
- Add a `docker_container` that uses that image and joins the network with a
  `networks_advanced` block, which references the network's `name` attribute.
- Don't publish any ports. It only needs to be reachable *inside* the network.

**Check:**
- `docker inspect <container> --format '{{json .NetworkSettings.Networks}}'` shows `app-net`.
- Run `terraform graph`. Can you see the arrows from container → network and container → image?

**Concept:** you never wrote "create the network first". Terraform worked out the order from
the references. That's the **dependency graph**.

---

## Step 3: Three backends with `count`

Change the single whoami container to `count = 3`.

- Name each one uniquely using `count.index` (e.g. `whoami-0`, `whoami-1`, `whoami-2`).
- Add a variable `backend_count` (type `number`, default `3`) and use it instead of the literal 3.

**Check:**
- `docker ps` shows 3 whoami containers.
- `terraform state list` shows `docker_container.whoami[0]`, `[1]`, `[2]`.

**Experiment:** run `terraform apply -var backend_count=2`. Which container does Terraform destroy?
Set it back to 3 afterwards.

---

## Step 4: Switch from `count` to `for_each`

Replace `count` with `for_each` over a **set of names**, e.g. `["alpha", "bravo", "charlie"]`.

- Change `backend_count` into a variable `backend_names` of type `set(string)`.
- Use `each.key` for the container name.

**Check:** `terraform state list` now shows `docker_container.whoami["alpha"]`, etc.

**Experiment:** remove `"bravo"` from the *middle* of the set and run `plan`. Compare this with
the `count` experiment in Step 3. Why is `for_each` safer when you remove an item from the middle?

**Concept:** `count` identifies instances by *position*, while `for_each` identifies them by *key*.

> Switching from `count` to `for_each` makes Terraform want to destroy and recreate every
> container, because their addresses change. That's fine here. In Step 8 you'll learn how to
> avoid it with `moved {}`.

---

## Step 5: Locals

Create `locals.tf` with:

- `project = "docker-multi"`
- `common_labels`: a map such as `{ project = local.project, managed_by = "terraform" }`

Then:

- Add a `labels` block to every container using the values from `local.common_labels`.
  *(Hint: a `dynamic "labels"` block with `for_each = local.common_labels`.)*
- Prefix container names with `local.project`, e.g. `docker-multi-whoami-alpha`.

**Check:** `docker ps --filter label=managed_by=terraform` shows only your project's containers.

**Concept:** a *variable* is an input someone can change. A *local* is a value computed inside the
configuration to avoid repeating yourself.

---

## Step 6: The nginx proxy, a volume and a config file

This step adds a **new, separate** container: a single nginx proxy that sits in front of the
whoami backends. Leave `docker_container.whoami` as it is. Everything below goes in **new**
resources. Do the parts in order, and run `plan` / `apply` after each one.

### 6a: Create the nginx image and container

- Add a `docker_image` resource for `nginx:latest`.
- Add a **new** `docker_container` resource (e.g. `docker_container.proxy`). It's **one**
  container, so it has no `for_each`.
- Name it using `local.project` (e.g. `docker-multi-proxy`) and give it the same labels as the
  backends. *(Hint: you can reuse the exact `dynamic "labels"` block.)*

**Check:** `docker ps` shows the proxy container running alongside the 3 backends.

### 6b: Network and port

In the **proxy** container:

- Join it to the same network as the backends (`networks_advanced`, like the whoami containers).
- Add a variable `proxy_port` (type `number`, default `8000`).
- Add a `ports` block that publishes container port `80` on host port `var.proxy_port`.

**Check:** open http://localhost:8000. You should see the default **"Welcome to nginx!"** page.
nginx is reachable, but it isn't proxying to the backends yet.

### 6c: Logs volume

- Add a `docker_volume` for the nginx logs. Name it after what it holds, using `local.project`
  (e.g. `docker-multi-proxy-logs`).
- In the **proxy** container, add a `volumes` block that mounts that volume at
  `/var/log/nginx`.
- If you added a `volumes` block to `docker_container.whoami` earlier, remove it. The
  backends don't need the volume.

**Check:**
- `docker volume ls` shows the logs volume.
- `docker inspect docker-multi-proxy --format '{{json .Mounts}}'` shows it mounted at
  `/var/log/nginx`.

> The official nginx image sends its logs to the container's output (`docker logs`) through
> symlinks in `/var/log/nginx`, so the volume may look empty. Run
> `docker exec docker-multi-proxy ls -l /var/log/nginx` to see why. The Terraform part still
> works, and the point here is learning the `docker_volume` → `volumes` reference.

### 6d: The config template

1. Create `nginx.conf.tftpl` (shape below) with an `upstream` block that lists the backends.
2. In the proxy container, render it with `templatefile()` and upload it to
   `/etc/nginx/conf.d/default.conf` using an `upload` block (`content = templatefile(...)`).
3. Pass the **real backend container names** into the template (`docker-multi-alpha`, not
   `alpha`). *(Hint: build the list with a `for` expression over `docker_container.whoami`
   rather than over `var.backend_names`. Step 6's **Concept** explains why that matters.)*
4. Inside the template, loop over the names. *(Hint: `%{ for name in backends ~}` …
   `%{ endfor ~}`.)*

Minimal `nginx.conf.tftpl` shape (fill in the loop yourself):

```nginx
upstream backends {
    # one "server <name>:80;" line per backend
}

server {
    listen 80;
    location / {
        proxy_pass http://backends;
    }
}
```

**Check:**
- Run `terraform plan` before applying. Changing an `upload` replaces the proxy container.
- Run `curl localhost:8000` several times. The `Hostname:` line should change between backends.
- If you get a `502 Bad Gateway`, the names in the rendered config don't match the real
  container names. Run `docker exec docker-multi-proxy cat /etc/nginx/conf.d/default.conf`
  to see what was uploaded.

**Concept:** nginx depends on the backends *through* the template. If the names come from
`docker_container.whoami`, Terraform knows to create the backends first. If they come from
`var.backend_names`, it doesn't. Confirm it in `terraform graph`.

---

## Step 7: Variable validation and outputs

Validation:
- `proxy_port` must be between 1024 and 65535.
- `backend_names` must contain at least 1 and at most 5 names.

Outputs:
- `proxy_url`, e.g. `"http://localhost:8000"`
- `backend_names`, a list of the actual container names (use a `for` expression over the
  `for_each` resource)
- `network_id`

**Check:**
- `terraform apply -var proxy_port=80` fails with *your* error message.
- `terraform output` and `terraform output -json` show the values.

---

## Step 8: State skills

Use your running stack for these:

1. **Inspect:** `terraform state list`, then `terraform state show` on one container.
2. **Drift:** stop one backend by hand (`docker stop <name>`), then run `terraform plan`. What does
   Terraform want to do? Apply to fix it.
3. **Rename safely:** rename the resource `docker_container.whoami` to `docker_container.backend`
   in your code and add a `moved {}` block. `plan` should show **no** destroy/create.
4. **Import:** create a container by hand
   (`docker run -d --name imported nginx:latest`), write a matching `docker_container` resource,
   and bring it under Terraform with an `import {}` block. Iterate until `plan` shows no changes.
5. **Forget:** remove the imported container from state with a `removed {}` block (or
   `terraform state rm`). Check that the container still exists in Docker.

---

## Step 9: Clean up

`terraform destroy`, then check that `docker ps -a`, `docker network ls` and `docker volume ls` are
clean. Also remove the `imported` container from Step 8 by hand.

---

## Stretch goals

- Use `docker_image` with `keep_locally = true` and work out when you'd want that.
- Add a `healthcheck` block to the backends.
- Add a `lifecycle { create_before_destroy = true }` and see how `plan` changes.
- Use `terraform console` to experiment with expressions (`[for n in var.backend_names : upper(n)]`).
- Move the backend definition into a **module** (`modules/backend/`). That's the next project.

---

## Notes

Use this section for your own notes as you go: what surprised you, errors you hit and how you
fixed them.

-
