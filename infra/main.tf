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

resource "hcloud_network_subnet" "sub-nat" {
  network_id = hcloud_network.main-network.id
  type = "cloud"
  network_zone = "eu-central"
  ip_range = "10.0.3.0/24"  
}

resource "hcloud_firewall" "fw-lb" {
  name = "fwlb"
  rule {
    direction = "in"
    protocol = "tcp"
    port = "443"
    source_ips = [ 
      "0.0.0.0/0",
      "::/0"
     ]
  }

  rule {
    direction = "in"
    protocol = "tcp"
    port = "80"
    source_ips = [ 
      "0.0.0.0/0",
      "::/0"
     ]
  }

  rule {
    direction = "out"
    protocol = "tcp"
    port = "443"
    destination_ips = [
      "10.0.1.0/24"
    ]
  }

  rule {
    direction = "out"
    protocol = "tcp"
    port = "80"
    destination_ips = [
      "10.0.1.0/24"
    ]
  }

}

resource "hcloud_firewall" "fw-k3s" {
  name = "fwk3s"
  rule {
    direction = "in"
    protocol = "tcp"
    port = "443"
    source_ips = [ 
      "10.0.1.0/24"
     ]
  }

  rule {
    direction = "in"
    protocol = "tcp"
    port = "80"
    source_ips = [ 
      "10.0.1.0/24"
     ]
  }

  rule {
    direction = "out"
    protocol = "tcp"
    port = var.db_port # change default port for db
    destination_ips = [
      "10.0.2.0/24"
    ]
  }
}

resource "hcloud_firewall" "fw-db" {
  name = "fwdb"
  rule {
    direction = "in"
    protocol = "tcp"
    port = var.db_port # change default port for db
    source_ips = [ 
      "10.0.1.0/24"
     ]
  }

}


data "hcloud_ssh_key" "my_key" {
  name = "loki"
}


resource "hcloud_server" "master_k3s" {
  name = "master-k3s"
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  ssh_keys = [ data.hcloud_ssh_key.my_key.id ]
  user_data = templatefile("./cloud-init/k3s-master.yaml", {
    TAILSCALE_AUTHKEY = var.tailscale_authkey
  }) 
  public_net {
      ipv4_enabled = false # set to false after test only private
      ipv6_enabled = false
    }
    network {
      network_id = hcloud_network.main-network.id
    }
    depends_on = [ hcloud_network_subnet.sub-k3s, hcloud_server.nat_server ]
}

resource "hcloud_server" "db_main" {
  name = "main-db"
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  user_data = templatefile("./cloud-init/db.yaml", {
    TAILSCALE_AUTHKEY = var.tailscale_authkey
  })
  public_net {
      ipv4_enabled = false # set to false after test only private
      ipv6_enabled = false
    }
  network {
      network_id = hcloud_network.main-network.id
    }
    depends_on = [ hcloud_network_subnet.sub-db, hcloud_server.nat_server ]
  
}

resource "hcloud_server" "nat_server" {
  name = "nat-server"
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  user_data = templatefile("./cloud-init/nat-gateway.yaml", {
    TAILSCALE_AUTHKEY = var.tailscale_authkey
  })
  ssh_keys = [ data.hcloud_ssh_key.my_key.id ]
  public_net {
      ipv4_enabled = true # set to false after test only private
      ipv6_enabled = false
    }
  network {
      network_id = hcloud_network.main-network.id
    }
    depends_on = [ hcloud_network_subnet.sub-nat ]
  
}
