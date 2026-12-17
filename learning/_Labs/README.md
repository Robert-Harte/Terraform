# Terraform Labs – Objectives 1–7

Five hands-on labs for the Terraform Associate (004) exam. Each one builds on the one before.
Labs 1–3 cover the basics. Labs 4 and 5 together cover **every sub-objective of objectives 1–7**.
Objective 8 (HCP Terraform) needs an HCP account and is not covered here.
Written by Claude as practice material; not from the course. First version 2026-12-10,
extended to five labs 2026-12-17.

Everything runs locally against Docker, so there is no cloud account and no cost.

| Lab | Folder | What it practises | Objectives |
|---|---|---|---|
| 1 | [lab-01-first-resources](lab-01-first-resources/README.md) | Providers, resources, `init` / `plan` / `apply` / `destroy`, the state file | 1, 2, 3 |
| 2 | [lab-02-variables-and-outputs](lab-02-variables-and-outputs/README.md) | Addresses, references, variables, `.tfvars` and precedence, outputs, forced replacement | 3, 4 |
| 3 | [lab-03-desired-state-and-drift](lab-03-desired-state-and-drift/README.md) | Desired vs current state, drift, `-refresh-only`, `fmt` and `validate` | 1, 2, 3, 6 |
| 4 | [lab-04-configuration-in-depth](lab-04-configuration-in-depth/README.md) | Four providers, complex types, functions, data sources, `depends_on`, custom conditions, sensitive values and Vault, saved plans | 1, 2, 3, **4** |
| 5 | [lab-05-modules-state-and-operations](lab-05-modules-state-and-operations/README.md) | Local and registry modules, `moved`, a Postgres backend with locking, drift, import with generated config, state CLI, `TF_LOG` | 2, 3, **5, 6, 7** |

## Exam coverage

| Objective | Sub-objectives | Labs |
|---|---|---|
| 1 Infrastructure as Code | 1a what IaC is · 1b advantages · 1c multi-cloud and service-agnostic | 1, 3, **4** |
| 2 Terraform fundamentals | 2a install and version providers · 2b how providers are used · 2c multiple providers · 2d state | 1, **4**, 5 |
| 3 Core workflow | 3a workflow · 3b init · 3c validate · 3d plan · 3e apply · 3f destroy · 3g fmt | 1–3, **4**, 5 |
| 4 Configuration | 4a resource vs data · 4b references · 4c variables and outputs · 4d complex types · 4e expressions and functions · 4f dependencies · 4g custom conditions · 4h sensitive data and Vault | 2, **4** |
| 5 Modules | 5a sources · 5b variable scope · 5c using modules · 5d versions | **5** |
| 6 State management | 6a local backend · 6b locking · 6c remote backend · 6d drift | 3, **5** |
| 7 Maintenance | 7a import · 7b inspect state · 7c verbose logging | **5** |
| 8 HCP Terraform | 8a–8d | not covered |

## Before you start

- `terraform version` prints 1.x (this machine has 1.17.3; the exam tests 1.12).
- `docker ps` works without `sudo`.
- Work inside each lab's folder; each one is a separate Terraform root module with its own state.
  Lab 5 has two root modules (`bootstrap/` and `stack/`).
- The labs use the `kreuzwerker/docker` provider, pinned to `~> 4.0` like the other projects here.
  Lab 4 adds `hashicorp/random`, `hashicorp/vault` and `hashicorp/http`.
- **Pin the Docker host** in every lab's provider block. This machine has two Docker engines
  (native and Docker Desktop), and an empty `provider "docker" {}` can talk to the wrong one:

  ```hcl
  provider "docker" {
    host = "unix:///var/run/docker.sock"
  }
  ```

- Ports used: 8080–8083 (Labs 1–3), 8091–8092 and 8200 for Vault (Lab 4), 8095–8096 and 5432 (Lab 5).

## Rules for yourself

- Write the code yourself from the task and the docs. The solution at the bottom of each README is
  folded; open it only to check your work or when stuck.
- After every change: `terraform fmt` → `terraform validate` → `terraform plan` → `terraform apply`.
- Read the plan and predict what it will say before running it.
- Answer each lab's questions in your own words before opening the solution. They are close to the
  style of the exam's questions.
- Finish each lab with `terraform destroy`, then check `docker ps -a` and `docker network ls`.

**Docs to keep open:**
- Docker provider: https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs
- Terraform language: https://developer.hashicorp.com/terraform/language
- Exam objectives: https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004

The `.gitignore` in this folder keeps `.terraform/`, state files, saved plans and logs out of git for
all labs. Commit each lab's `.terraform.lock.hcl`.
