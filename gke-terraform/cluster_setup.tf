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
  node_count = 1

  node_config {
    preemptible  = false
    machine_type = "e2-medium"
    disk_type = "pd-balanced"
    disk_size_gb = 60
  }
}

