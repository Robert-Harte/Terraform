variable "web_port" {
  description = "The port used by the local host"
  type        = number
  default     = 8081
}

variable "environment" {
  description = "The name of the Environment"
  type        = string
  default     = "dev"
}

variable "busybox_sleep" {
  type    = number
  default = 300
}