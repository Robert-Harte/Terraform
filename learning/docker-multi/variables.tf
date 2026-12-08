variable "backend_names" {
  description = "Set of names for the backend containers"
  type        = set(string)
  default     = ["alpha", "bravo", "charlie"]

  validation {
    condition     = length(var.backend_names) >= 1 && length(var.backend_names) <= 5
    error_message = "backend_names must contain between 1 and 5 names"
  }
}

variable "proxy_port" {
  description = "Port for the proxy container"
  type        = number
  default     = 8000

  validation {
    condition     = var.proxy_port >= 1024 && var.proxy_port <= 65535
    error_message = "proxy_port value is invalid! Range must be between 1024 and 65535."
  }
}