output "id" {
  description = "The ID of the topic"
  value       = redpanda_topic.this.id
}

output "name" {
  description = "The name of the topic"
  value       = redpanda_topic.this.name
}

output "partition_count" {
  description = "The number of partitions for the topic"
  value       = redpanda_topic.this.partition_count
}

output "replication_factor" {
  description = "The replication factor for the topic"
  value       = redpanda_topic.this.replication_factor
}
