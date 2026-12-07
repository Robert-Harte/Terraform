variable "backend_names" {
  description = "Set of names for the backend containers"
  type        = set(string)
  default     = ["alpha", "bravo", "charlie"]
}