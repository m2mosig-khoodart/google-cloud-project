variable "project_id" {}
variable "frontend_ip" {}


provider "google" {
  project = var.project_id
  zone    = "europe-west12-a"
}

resource "google_compute_instance" "loadgen" {
  name         = "loadgen"
  machine_type = "e2-small"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    network = "default"
    access_config {}
  }

  metadata_startup_script = file("start.sh", {ip = var.var.frontend_ip })
}
