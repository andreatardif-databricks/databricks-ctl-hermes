output "id" {
  description = "Datadog monitor ID"
  value       = datadog_monitor.this.id
}

output "name" {
  description = "Datadog monitor name"
  value       = datadog_monitor.this.name
}
