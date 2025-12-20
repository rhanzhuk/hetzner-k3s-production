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

resource "hcloud_ssh_key" "pub_key" {
  name = "some_test_name_of_key"
  public_key = file("~/.ssh/id_rsa.pub")
}


# Network
resource "hcloud_network" "main-network" {
  name = "demo-infra"
  ip_range = "10.0.0.0/16" 
}

resource "hcloud_network_subnet" "k3s-subnet" {
  network_id = hcloud_network.main-network.id
  type = "cloud"
  network_zone = "eu-central"
  ip_range = "10.0.1.0/24"
  
}

resource "hcloud_network_subnet" "db-subnet" {
  network_id = hcloud_network.main-network.id
  type = "cloud"
  network_zone = "eu-central"
  ip_range = "10.0.2.0/24"
  
}

resource "hcloud_network_subnet" "management-subnet" {
  network_id = hcloud_network.main-network.id
  type = "cloud"
  network_zone = "eu-central"
  ip_range = "10.0.3.0/24"
  
}




resource "hcloud_network_route" "route_priv" {
  network_id  = hcloud_network.main-network.id
  destination = "0.0.0.0/0"
  gateway     = "10.0.1.2"
  #depends_on = [ hcloud_server.nat_server ]
}



# Servers
resource "hcloud_server" "k3s_master" {
  name = "k3s-master"
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  ssh_keys = [hcloud_ssh_key.pub_key.id]
  user_data = file("./cloud-init/servers.yaml") 
  public_net {
      ipv4_enabled = false # set to false after test only private
      ipv6_enabled = false
    }
    network {
      network_id = hcloud_network.main-network.id
      ip = "10.0.1.10"
    }
    depends_on = [ hcloud_network_subnet.k3s-subnet ]
}

resource "hcloud_server" "k3s_node" {
  for_each = var.k3s_nodes

  name = each.key
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  ssh_keys = [hcloud_ssh_key.pub_key.id]

  user_data = file("./cloud-init/servers.yaml") 

  public_net {
      ipv4_enabled = false 
      ipv6_enabled = false
    }
    network {
      network_id = hcloud_network.main-network.id
      ip = each.value.ip
    }
    depends_on = [ hcloud_network_subnet.k3s-subnet ]
}

resource "hcloud_server" "postgres_db" {
  for_each = var.postgres_nodes
  name = each.key
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  ssh_keys = [hcloud_ssh_key.pub_key.id]

  user_data = file("./cloud-init/servers.yaml")

  public_net {
      ipv4_enabled = false 
      ipv6_enabled = false
    }
    network {
      network_id = hcloud_network.main-network.id
      ip = each.value.ip
    }
    depends_on = [ hcloud_network_subnet.db-subnet ]
  
}

resource "hcloud_server" "nat_server" {
  name = "nat-server"
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  user_data = file("./cloud-init/nat-gateway.yaml")
  ssh_keys = [hcloud_ssh_key.pub_key.id]
  public_net {
      ipv4_enabled = true # set to false after test only private
      ipv6_enabled = true
    }
  network {
      network_id = hcloud_network.main-network.id
      ip = "10.0.1.2"
      
    }
    depends_on = [ hcloud_network_subnet.k3s-subnet ]
}

resource "hcloud_server" "bastion" {
  name = "bastion-instalation"
  server_type = "cx23"
  image = "ubuntu-24.04"
  location = "hel1"
  ssh_keys = [hcloud_ssh_key.pub_key.id]
  public_net {
      ipv4_enabled = true 
      ipv6_enabled = true
    }
  network {
      network_id = hcloud_network.main-network.id
      ip = "10.0.3.2"
      
    }
    depends_on = [ hcloud_network_subnet.management-subnet ]

}


# TODO create outputs
output "nat_server_public_ip" {
  value = hcloud_server.nat_server.ipv4_address
}

output "bastion_public_ip" {
  value = hcloud_server.bastion.ipv4_address
}

output "postgres_private_ips" {
  value = {
    for name, adr in hcloud_server.postgres_db :
    name => one(adr.network).ip
  }
}

output "k3s_master_ip" {
  value = one(hcloud_server.k3s_master.network).ip
}

output "k3s_node_private_ips" {
  value = {
    for name, adr in hcloud_server.k3s_node :
    name => one(adr.network).ip
  }
}



resource "local_file" "ansible_ini" {
  filename = "${path.module}/../ansible/inventory.ini"

  content = templatefile("${path.module}/../ansible/inventory.ini.tpl", {
    bastion_ip = hcloud_server.bastion.ipv4_address,
    master_k3s_ip = one(hcloud_server.k3s_master.network).ip,
    k3s_nodes = {
      for name, adr in hcloud_server.k3s_node :
      name => {
        ip = one(adr.network).ip
      }
    },
    postgres_nodes = {
      for name, adr in hcloud_server.postgres_db :
      name => {
        ip = one(adr.network).ip
      }
    }
  })
  
}




# FW 
/*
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
*/

