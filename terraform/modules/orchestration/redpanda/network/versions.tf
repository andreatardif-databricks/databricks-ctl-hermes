terraform {
  required_version = ">= 1.3"

  required_providers {
    redpanda = {
      source  = "redpanda-data/redpanda"
      version = ">= 0.8.0"
    }
  }
}
