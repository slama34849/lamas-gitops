# Each node VM runs as this service account. By default GKE would use the
# Compute Engine default SA, which often has the broad "Editor" role. A
# dedicated SA with only the permissions nodes need is much safer.
resource "google_service_account" "nodes" {
  account_id   = "${var.name}-nodes"
  display_name = "GKE node service account for ${var.name}"

  depends_on = [google_project_service.this]
}

locals {
  node_roles = [
    "roles/container.defaultNodeServiceAccount", # write logs/metrics, the GKE-recommended minimum
    "roles/artifactregistry.reader",             # pull images from our Artifact Registry
  ]
}

resource "google_project_iam_member" "nodes" {
  for_each = toset(local.node_roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.nodes.email}"
}
