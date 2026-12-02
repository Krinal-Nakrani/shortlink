variable "project" {
  description = "Prefix for every resource name"
  type        = string
  default     = "shortlink"
}

variable "network_name" {
  description = "Docker network shared by all ShortLink containers"
  type        = string
  default     = "shortlink-net"
}

variable "docker_host" {
  description = "How Terraform reaches the Docker engine"
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "postgres_user" {
  description = "PostgreSQL user"
  type        = string
  default     = "shortlink"
}

variable "postgres_db" {
  description = "PostgreSQL database name"
  type        = string
  default     = "shortlink"
}

variable "postgres_password" {
  description = "PostgreSQL password. Set it in terraform.tfvars, which is never committed."
  type        = string
  sensitive   = true
}
