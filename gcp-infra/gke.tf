# ---------------------------------------------------------------------------
# Cluster (the control plane)
# Google runs and manages the control plane (API server, etcd, scheduler).
# You only see it as an API endpoint.
# ---------------------------------------------------------------------------
resource "google_container_cluster" "primary" {
  name     = var.name
  location = var.zone # a zone = zonal cluster; a region would give 3 control-plane replicas (and cost more)

  network    = google_compute_network.vpc.id
  subnetwork = google_compute_subnetwork.gke.id

  # A cluster must be created with a node pool, so GKE makes a throwaway
  # "default-pool" and we delete it right away. We manage our own node pool
  # below as a separate resource, so changing nodes never touches the cluster.
  remove_default_node_pool = true
  initial_node_count       = 1

  # Lets `terraform destroy` delete the cluster. Turn this on for real environments.
  deletion_protection = false

  # VPC-native: Pods and Services get IPs from the subnet's secondary ranges.
  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {
    cluster_secondary_range_name  = google_compute_subnetwork.gke.secondary_ip_range[0].range_name
    services_secondary_range_name = google_compute_subnetwork.gke.secondary_ip_range[1].range_name
  }

  # Private nodes: no public IPs on the VMs. The control plane keeps a public
  # endpoint so kubectl on your laptop can reach it (restricted below).
  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
  }

  master_authorized_networks_config {
    cidr_blocks {
      cidr_block   = var.master_authorized_cidr
      display_name = "kubectl access"
    }
  }

  # GKE upgrades the control plane and nodes automatically along this channel.
  release_channel {
    channel = "REGULAR"
  }

  # Lets Pods use a Kubernetes ServiceAccount mapped to a Google service
  # account (no JSON keys needed). Useful later if your app calls GCP APIs.
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  depends_on = [google_project_service.this]
}

# ---------------------------------------------------------------------------
# Node pool (the worker VMs where your Pods actually run)
# ---------------------------------------------------------------------------
resource "google_container_node_pool" "primary" {
  name     = "${var.name}-pool"
  cluster  = google_container_cluster.primary.id
  location = var.zone

  initial_node_count = var.node_count

  autoscaling {
    min_node_count = 1
    max_node_count = 3
  }

  management {
    auto_repair  = true # recreate unhealthy nodes
    auto_upgrade = true # keep node version in line with the control plane
  }

  node_config {
    machine_type = var.machine_type
    spot         = var.use_spot
    disk_size_gb = 50
    disk_type    = "pd-balanced"

    service_account = google_service_account.nodes.email
    # With a dedicated SA, permissions come from IAM roles, so the scope is
    # left broad and IAM does the real restricting (Google's recommended setup).
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]

    # Required for Workload Identity on these nodes.
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    labels = {
      env = "learning"
    }
  }

  depends_on = [google_project_iam_member.nodes]
}
