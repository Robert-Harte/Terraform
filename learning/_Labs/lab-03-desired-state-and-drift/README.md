# Lab 3 – Desired state, drift and code quality

**Goal:** see how Terraform compares the desired state with the real world, what happens when someone
changes things outside Terraform, and how `fmt` and `validate` keep code clean.

**Objectives practised:** 1b (declarative, desired state), 2d (state), 3c (validate), 3g (formatting),
6d (drift).

## Task

### Part A – Desired state

1. Copy your Lab 1 code into this folder. Change the container's name to `lab3-nginx` and its host
   port to `8083`. Initialise and apply.
2. Plan again without changing anything. What does it say?
3. Give the container an environment variable `LAB=3` and plan. Is it an update in place or a replacement?

### Part B – Drift

4. Apply step 3. Then delete the container using Docker, not Terraform.
5. Plan. What does Terraform want to do, and why?
6. Apply, to bring the real world back to the desired state.
7. Delete the container with Docker again. This time run a **refresh-only** plan and compare it with
   step 5. Then apply to recreate the container.

### Part C – Code quality

8. Break the formatting on purpose: wrong indentation, misaligned `=` signs.
9. Check the formatting without changing any file, and note the command's exit code. Then fix the
   formatting with Terraform and look at the file again.
10. Misspell an argument name and validate. Fix it and validate again.
11. Destroy everything.

## Hints

- Look up the `env` argument of `docker_container`.
- `terraform plan` has a `-refresh-only` option.
- `terraform fmt` has a `-check` option. `echo $?` prints the exit code of the last command.

## Checks

- Step 2 reports `No changes. Your infrastructure matches the configuration.`
- Step 5 plans to create the container again.
- The formatting check exits non-zero on badly formatted code, and `0` after formatting.
- `terraform validate` names the bad argument and its line.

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
