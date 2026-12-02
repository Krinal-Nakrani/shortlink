output "network_name" {
  value = docker_network.shortlink.name
}

output "postgres_container" {
  value = docker_container.postgres.name
}

output "redis_container" {
  value = docker_container.redis.name
}

output "data_volumes" {
  value = [docker_volume.pgdata.name, docker_volume.redisdata.name]
}
