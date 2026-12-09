# A brand-new project has almost every API turned off. Terraform can't create
# a VPC or cluster until the matching API is enabled.
locals {
  services = [
    "compute.googleapis.com",          # VPC, subnets, VMs, NAT
    "container.googleapis.com",        # GKE
    "iam.googleapis.com",              # service accounts
    "artifactregistry.googleapis.com", # container image registry
  ]
}

resource "google_project_service" "this" {
  for_each = toset(local.services)

  service = each.value

  # Leave APIs on when running `terraform destroy`; turning them off can break
  # other things in the project and is slow to undo.
  disable_on_destroy = false
}
