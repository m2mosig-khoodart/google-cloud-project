variable "project_id" {}

provider "google" {
  project = var.project_id
}


resource "google_container_cluster" "primary" {
  name     = "shop"
  location = "europe-west12-a"

  # Required prior to GKE 1.36.4-gke.1469000 to use separately managed node pools
  # remove_default_node_pool = true
   initial_node_count       = 0
   deletion_protection = false
}

resource "google_container_node_pool" "primary_nodes" {
  name       = "my-node-pool"
  location   = "europe-west12-a"
  cluster    = google_container_cluster.primary.name
  node_count = 4 

  node_config {
    machine_type = "e2-medium"
    disk_type = "pd-balanced"
    disk_size_gb = 60
  }
}


resource "terraform_data" "deploy" {
  depends_on = [google_container_node_pool.primary_nodes] #FOUND IT!!! "DEPENDS ON MEANS IT WAITS FOR THE NODE TO BE READYYY

  provisioner "local-exec" {
    command = "ansible-playbook kube_conf.yml -e project_id=${var.project_id}"
  }

  provisioner "local-exec" {
    command = "ansible-playbook deploy_onlineshop.yml"
  }
#we keep canary outside the deployment because we onmly need it if we want to release a new version.
  provisioner "local-exec" { #added in canary step, to install istio
    command = "ansible-playbook monit/deploy_monit.yml"
  }
}

