# Terraform Labs – Objectives 1–2

Three hands-on labs for weeks 1–3 of my Terraform Associate 004 study plan, covering
**Objective 1 (Infrastructure as Code with Terraform)** and **Objective 2 (Terraform Fundamentals)**.
Written by Claude on 2026-12-10 as practice material; not from the course.

Everything runs locally against Docker, so there is no cloud account and no cost.

| Lab | Folder | What it practises |
|---|---|---|
| 1 | [lab-01-first-resources](lab-01-first-resources/README.md) | Providers, resources, `init` / `plan` / `apply` / `destroy`, the state file |
| 2 | [lab-02-variables-and-outputs](lab-02-variables-and-outputs/README.md) | HCL blocks and addresses, references, variables, outputs, forced replacement |
| 3 | [lab-03-desired-state-and-drift](lab-03-desired-state-and-drift/README.md) | Desired vs current state, drift, `-refresh-only`, `fmt` and `validate` |

## Before you start

- `terraform version` prints 1.x (this machine has 1.17.3).
- `docker ps` works without `sudo`.
- Work inside each lab's folder; each one is a separate Terraform root module with its own state.
- The labs use the `kreuzwerker/docker` provider, pinned to `~> 4.0` like the other projects here.
- **Pin the Docker host** in every lab's provider block. This machine has two Docker engines
  (native and Docker Desktop), and an empty `provider "docker" {}` can talk to the wrong one:

  ```hcl
  provider "docker" {
    host = "unix:///var/run/docker.sock"
  }
  ```

## Rules for yourself

- Write the code yourself from the task and the docs. The solution at the bottom of each README is
  folded; open it only to check your work or when stuck.
- After every change: `terraform fmt` → `terraform validate` → `terraform plan` → `terraform apply`.
- Read the plan and predict what it will say before running it.
- Finish each lab with `terraform destroy`, then check `docker ps -a` and `docker network ls`.

**Docs to keep open:**
- Docker provider: https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs
- Terraform language: https://developer.hashicorp.com/terraform/language

The `.gitignore` in this folder keeps `.terraform/` and state files out of git for all three labs.
Commit each lab's `.terraform.lock.hcl`.
