terraform {
  required_version = ">= 1.6.0"

  required_providers {
    docker = {
      # The Terraform Registry only carries older versions of this provider,
      # so we install it from the OpenTofu registry.
      source  = "registry.opentofu.org/kreuzwerker/docker"
      version = "3.9.0"
    }
  }
}

provider "docker" {
  host = var.docker_host
}

# ---- Network ----
resource "docker_network" "shortlink" {
  name = var.network_name
}

# ---- Volumes (data survives container restarts) ----
resource "docker_volume" "pgdata" {
  name = "${var.project}-pgdata"
}

resource "docker_volume" "redisdata" {
  name = "${var.project}-redisdata"
}

# ---- Images ----
resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = true
}

resource "docker_image" "redis" {
  name         = "redis:7-alpine"
  keep_locally = true
}

# ---- PostgreSQL ----
resource "docker_container" "postgres" {
  name    = "${var.project}-postgres"
  image   = docker_image.postgres.image_id
  restart = "unless-stopped"

  env = [
    "POSTGRES_USER=${var.postgres_user}",
    "POSTGRES_PASSWORD=${var.postgres_password}",
    "POSTGRES_DB=${var.postgres_db}",
  ]

  networks_advanced {
    name    = docker_network.shortlink.name
    aliases = ["postgres"]
  }

  volumes {
    volume_name    = docker_volume.pgdata.name
    container_path = "/var/lib/postgresql/data"
  }

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.postgres_user} -d ${var.postgres_db}"]
    interval = "5s"
    timeout  = "3s"
    retries  = 10
  }
}

# ---- Redis ----
resource "docker_container" "redis" {
  name    = "${var.project}-redis"
  image   = docker_image.redis.image_id
  restart = "unless-stopped"
  command = ["redis-server", "--appendonly", "yes"]

  networks_advanced {
    name    = docker_network.shortlink.name
    aliases = ["redis"]
  }

  volumes {
    volume_name    = docker_volume.redisdata.name
    container_path = "/data"
  }

  healthcheck {
    test     = ["CMD", "redis-cli", "ping"]
    interval = "5s"
    timeout  = "3s"
    retries  = 10
  }
}
