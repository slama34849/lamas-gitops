variable "project_id" {
  description = "GCP project ID to deploy into."
  type        = string
}

variable "region" {
  description = "Region for the VPC subnet, NAT and Artifact Registry."
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "Zone for the cluster. A zonal cluster is cheaper than a regional one (the GKE free tier covers one zonal cluster's management fee)."
  type        = string
  default     = "us-central1-a"
}

variable "name" {
  description = "Prefix used for all resource names."
  type        = string
  default     = "learn-gke"
}

variable "machine_type" {
  description = "VM type for the worker nodes."
  type        = string
  default     = "e2-medium" # 2 vCPU (shared), 4 GB RAM
}

variable "node_count" {
  description = "Initial number of nodes in the node pool."
  type        = number
  default     = 2
}

variable "use_spot" {
  description = "Use Spot VMs for nodes (~60-90% cheaper, but Google can reclaim them at any time)."
  type        = bool
  default     = false
}

variable "master_authorized_cidr" {
  description = "CIDR allowed to reach the Kubernetes API. Set to your public IP (curl -s ifconfig.me)/32 to lock it down."
  type        = string
  default     = "0.0.0.0/0"
}
