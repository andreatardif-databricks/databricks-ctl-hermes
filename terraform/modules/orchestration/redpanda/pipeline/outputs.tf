output "id" {
  description = "The unique identifier of the pipeline"
  value       = redpanda_pipeline.this.id
}

output "display_name" {
  description = "Display name of the pipeline"
  value       = redpanda_pipeline.this.display_name
}

output "state" {
  description = "Current state of the pipeline"
  value       = redpanda_pipeline.this.state
}

output "url" {
  description = "URL to connect to the pipeline's HTTP server, if applicable"
  value       = redpanda_pipeline.this.url
}
