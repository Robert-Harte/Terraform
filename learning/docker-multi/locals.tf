locals {
  project = "docker-multi"
  common_labels = {
    project    = local.project
    managed_by = "terraform"
  }
}