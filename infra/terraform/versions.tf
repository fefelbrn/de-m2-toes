terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.9"
    }
  }

  backend "gcs" {
    bucket = "data-engineering-i2-toes-tfstate"
    prefix = "toes/platform"
  }
}

provider "google" {
  project = "data-engineering-i2"
  region  = "europe-west1"

  # Convention in docs/costs.md. Applied to every resource that accepts labels.
  default_labels = {
    team        = "toes"
    environment = "prod"
    managed_by  = "terraform"
  }
}