terraform {
  required_providers {
    hcloud = {
        source = "hetznercloud/hcloud"
        version = "~> 1.56.0"
    }
  }
  required_version = ">= 1.6.0"
}

variable "hcloud_token" {
    description = "Hetzner Cloud API token"
    type = string
    sensitive = true
}

provider "hcloud" {
    token = var.hcloud_token
}

resource "hcloud_network" "main-network" {
  name = "demo-infra"
  ip_range = "10.0.0.0/16" 
}

resource "hcloud_network_subnet" "sub-k3s" {
  network_id = hcloud_network.main-network.id
  type = "cloud"
  network_zone = "eu-central"
  ip_range = "10.0.1.0/24"
}

resource "hcloud_network_subnet" "sub-db" {
  network_id = hcloud_network.main-network.id
  type = "cloud"
  network_zone = "eu-central"
  ip_range = "10.0.2.0/24"  
}






resource "hcloud_server" "first_server" {
    name = "server-test"
    server_type = "cax11"
    image = "ubuntu-24.04"
    location = "hel1"
}