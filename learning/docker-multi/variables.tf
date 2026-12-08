variable "backend_names" {
  description = "Set of names for the backend containers"
  type        = set(string)
  default     = ["alpha", "bravo", "charlie", "delta"]
}

variable "proxy_port" {
  description = "Port for the proxy container"
  type        = number
  default     = 8000
}