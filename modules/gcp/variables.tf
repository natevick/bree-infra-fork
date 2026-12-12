variable "project_id" {
  description = "The Google Cloud project the install lives in."
  type        = string
}

variable "region" {
  description = "Region of the cluster, the database and the registry."
  type        = string
}

variable "zones" {
  description = "Zones the node pools run in. Null takes the first two zones of the region."
  type        = list(string)
  default     = null
}

variable "name" {
  description = "Prefix of every resource the module creates."
  type        = string
  default     = "bree"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}[a-z0-9]$", var.name))
    error_message = "name is 3 to 16 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "labels" {
  description = "Labels added to the resources that take them."
  type        = map(string)
  default     = {}
}

variable "kubernetes_version" {
  description = "Minimum Kubernetes version of the control plane. Substrate needs pod certificates and cluster trust bundles, GA in 1.37."
  type        = string
  default     = "1.37"

  validation {
    condition     = tonumber(split(".", var.kubernetes_version)[0]) > 1 || tonumber(split(".", var.kubernetes_version)[1]) >= 37
    error_message = "kubernetes_version must be 1.37 or later."
  }
}

variable "cluster_deletion_protection" {
  description = "Refuse to destroy the cluster until this is set to false and applied."
  type        = bool
  default     = true
}

variable "manage_apis" {
  description = "Enable the Google APIs the module needs. Turn off where the project's APIs are managed elsewhere."
  type        = bool
  default     = true
}

variable "subnet_cidr" {
  description = "Primary range of the nodes' subnet."
  type        = string
  default     = "10.10.0.0/20"
}

variable "pods_cidr" {
  description = "Secondary range for pods."
  type        = string
  default     = "10.20.0.0/16"
}

variable "services_cidr" {
  description = "Secondary range for services."
  type        = string
  default     = "10.30.0.0/20"
}

variable "system_machine_type" {
  description = "Machine type of the system pool: Substrate's control plane and Bree's services."
  type        = string
  default     = "e2-standard-4"
}

variable "system_nodes_per_zone" {
  description = "Nodes of the system pool in each zone."
  type        = number
  default     = 1
}

variable "sandbox_machine_type" {
  description = "Machine type of the sandbox pool, which runs Substrate's workers. Each running agent takes one worker."
  type        = string
  default     = "n2-standard-16"
}

variable "sandbox_nodes_per_zone" {
  description = "Nodes of the sandbox pool in each zone. Fixed, not autoscaled: a node that goes away crashes the awake actors on it."
  type        = number
  default     = 1
}

variable "sandbox_disk_size_gb" {
  description = "Boot disk of a sandbox node. Snapshots are staged on it before they upload."
  type        = number
  default     = 200
}

variable "build_machine_type" {
  description = "Machine type of the build pool, the only nodes executors can land on."
  type        = string
  default     = "n2-standard-8"
}

variable "build_nodes_per_zone" {
  description = "Nodes of the build pool in each zone."
  type        = number
  default     = 1
}

variable "build_disk_size_gb" {
  description = "Boot disk of a build node."
  type        = number
  default     = 200
}

variable "sql_tier" {
  description = "Machine tier of the Cloud SQL instance."
  type        = string
  default     = "db-custom-2-8192"
}

variable "sql_high_availability" {
  description = "Run the instance regionally with a standby. Its replication is synchronous, which ADR 0028 requires of production."
  type        = bool
  default     = false
}

variable "sql_disk_size_gb" {
  description = "Initial disk of the Cloud SQL instance, which grows by itself."
  type        = number
  default     = 20
}

variable "sql_database_version" {
  description = "PostgreSQL version of the instance. 16 or later: the bootstrap grants use WITH SET."
  type        = string
  default     = "POSTGRES_17"
}

variable "sql_deletion_protection" {
  description = "Refuse to destroy the instance until this is set to false and applied."
  type        = bool
  default     = true
}

variable "snapshot_bucket_name" {
  description = "Name of the bucket for Substrate's snapshots, at most 56 characters. Null takes PROJECT-NAME-snapshots."
  type        = string
  default     = null

  validation {
    condition     = var.snapshot_bucket_name == null || length(var.snapshot_bucket_name) <= 56
    error_message = "snapshot_bucket_name is at most 56 characters, so the asset bucket's name fits Cloud Storage's limit."
  }
}

variable "bucket_force_destroy" {
  description = "Let destroying the module delete snapshots."
  type        = bool
  default     = false
}

variable "create_assets_bucket" {
  description = "Create NAME-assets, which Substrate's microVM sandboxes read their guest assets from. gVisor needs none."
  type        = bool
  default     = false
}
