variable "db_port" {
  type = number
  default = 5444
  description = "Custom port to Postgres"
}

variable "ssh_port" {
    type = number
    default = 22
    description = "Port to ssh jump server"
}

#variable "tailscale_authkey" {
#    sensitive = true
#    
#}

variable "k3s_nodes" {
  type = map(object({
    ip = string 
  }))
  default = {
    k3s-node-01 = { ip = "10.0.1.15" }
    k3s-node-02 = { ip = "10.0.1.16" }
    k3s-node-03 = { ip = "10.0.1.17" }
  }
}

variable "postgres_nodes" {
  type = map(object({
    ip = string
  }))
  default = {
    postgres-db-01 = { ip = "10.0.2.2" }
    postgres-db-02 = { ip = "10.0.2.3" }
  }
  
}

#variable "home_ip" {
#  type = string
#  description = "Home IP in CIDR"
#}
