# ---------------------------------------------------------------------------
# VPC
# Custom-mode VPC: we define our own subnets instead of letting GCP create one
# per region (auto mode) with ranges we don't control.
# ---------------------------------------------------------------------------
resource "google_compute_network" "vpc" {
  name                    = "${var.name}-vpc"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  depends_on = [google_project_service.this]
}

# ---------------------------------------------------------------------------
# Subnet
# A VPC-native GKE cluster needs three IP ranges:
#   - primary range   -> node VMs                          (10.10.0.0/20 = 4,096 IPs)
#   - "pods" range    -> every Pod gets a real VPC IP      (10.20.0.0/16 = 65,536 IPs)
#   - "services" range-> ClusterIP Services                (10.30.0.0/20 = 4,096 IPs)
# GKE gives each node a /24 out of the pods range (max 110 pods per node), so
# a /16 pod range supports up to 256 nodes.
# ---------------------------------------------------------------------------
resource "google_compute_subnetwork" "gke" {
  name          = "${var.name}-subnet"
  region        = var.region
  network       = google_compute_network.vpc.id
  ip_cidr_range = "10.10.0.0/20"

  # Lets nodes without public IPs still reach Google APIs (Artifact Registry,
  # Cloud Logging, etc.) over Google's internal network.
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "10.20.0.0/16"
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "10.30.0.0/20"
  }
}

# ---------------------------------------------------------------------------
# Cloud Router + Cloud NAT
# Our nodes are private (no public IP). NAT gives them outbound-only internet
# access so they can pull public images (e.g. node:22-alpine from Docker Hub).
# Nothing on the internet can initiate a connection *to* the nodes through NAT.
# ---------------------------------------------------------------------------
resource "google_compute_router" "router" {
  name    = "${var.name}-router"
  region  = var.region
  network = google_compute_network.vpc.id
}

resource "google_compute_router_nat" "nat" {
  name                               = "${var.name}-nat"
  router                             = google_compute_router.router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# No firewall rules needed here: GKE creates the rules it needs (control plane
# -> nodes, node <-> node) automatically. The VPC denies all other inbound by default.
