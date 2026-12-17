# Lab 3 – Desired state, drift and code quality

**Goal:** see how Terraform compares the desired state with the real world, what happens when someone
changes things outside Terraform, and how `fmt` and `validate` keep code clean.

**Objectives practised:** 1b (declarative, desired state), 2d (state), 3c (validate), 3g (formatting),
6d (drift).

## Task

### Part A – Desired state

1. Copy your Lab 1 `provider.tf` and `main.tf` into this folder, change the container name to
   `lab3-nginx` and the host port to `8083`. Run `terraform init` and apply.
2. Run `terraform plan` again without changing anything. What does it say?
3. Add an `env = ["LAB=3"]` argument to the container and run `plan`. Is it an update in place or a replacement?

### Part B – Drift

4. Apply step 3, then delete the container behind Terraform's back: `docker rm -f lab3-nginx`.
5. Run `terraform plan`. What does Terraform want to do, and why?
6. Run `terraform apply` to bring reality back to the desired state.
7. Delete the container again (`docker rm -f lab3-nginx`). This time run `terraform plan -refresh-only`
   and compare its output with step 5. Then `terraform apply` to recreate it.

### Part C – Code quality

8. Deliberately break the formatting: wrong indentation, misaligned `=` signs.
9. Run `terraform fmt -check` and note the exit code (`echo $?`). Then run `terraform fmt` and look at the file again.
10. Introduce an error, for example misspell `image` as `imge`, and run `terraform validate`. Fix it and validate again.
11. `terraform destroy`.

## Checks

- Step 2 reports `No changes. Your infrastructure matches the configuration.`
- Step 5 plans to **create** the container again, because state says it should exist but Docker no longer has it.
- `terraform fmt -check` exits non-zero on badly formatted code and `0` after `terraform fmt`.
- `terraform validate` names the bad argument and the line.

## Questions to answer

1. In your own words, what is the "desired state", and where does Terraform keep its record of the current state?
2. Why is it a bad idea to change Terraform-managed infrastructure by hand?
3. What is the difference between `terraform validate` and `terraform plan`?

<details>
<summary>Solution notes</summary>

- **Step 3:** whether changing `env` is an in-place update or a replacement depends on the provider.
  For the Docker provider most container settings force replacement, because an existing container's
  configuration can't be changed. Read the plan's `# forces replacement` markers.
- **Step 5:** Terraform refreshes state against Docker, sees the container is gone, and plans to create
  it again to match the configuration. This is drift being corrected.
- **Step 7:** `-refresh-only` reports that the container was deleted and proposes only to update the
  state to match. It never creates or changes infrastructure. `apply -refresh-only` is how you accept
  out-of-band changes into state.

**Answers**

1. The desired state is what the configuration says should exist. The current state is recorded in
   `terraform.tfstate` and refreshed from the real platform before each plan.
2. Manual changes create drift: the next `apply` may undo them, or replace resources unexpectedly.
3. `validate` checks syntax and internal consistency without contacting the platform. `plan` also
   reads state and the real infrastructure and works out the changes needed.

</details>
