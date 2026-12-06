variable "project_id" {
  type        = string
  description = "GCP project for this environment"
}

variable "environment" {
  type        = string
  description = "dev, test or prod"
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "environment must be dev, test or prod"
  }
}

variable "region" {
  type        = string
  default     = "europe-west2"
  description = "All customer data stays in London (ADR-0004)"
}

variable "gke_node_count" {
  type    = number
  default = 3
}

variable "gke_machine_type" {
  type    = string
  default = "e2-standard-4"
}

variable "db_tier" {
  type    = string
  default = "db-custom-2-7680"
}

variable "db_high_availability" {
  type    = bool
  default = false
}
