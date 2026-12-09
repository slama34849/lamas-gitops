# Private Docker registry for your own images (e.g. hello-kes:v1). GKE can't
# see images that only exist on your laptop, so you push them here first.
resource "google_artifact_registry_repository" "apps" {
  location      = var.region
  repository_id = "apps"
  format        = "DOCKER"
  description   = "Images for ${var.name}"

  depends_on = [google_project_service.this]
}
