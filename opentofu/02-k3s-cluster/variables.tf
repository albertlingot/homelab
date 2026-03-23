variable "k3s_nodes" {
  description = "Cluster Nodes configuration"
  type = map(object({
    id              = number
    cpu             = number
    sockets         = number
    cpu_type        = string
    memory          = number
    ip              = string
    order           = number
    delay           = number
    root_disk_size  = number
    data_disk_size  = number
    add_data_disk   = bool
  }))
  default = {
    "k3s-master"    = { id = 110, cpu = 2, sockets = 1, cpu_type = "x86-64-v2-AES", memory = 2048, ip = "192.168.30.130", order = 1, delay = 60, root_disk_size = 32, data_disk_size = 0, add_data_disk = false }
    "k3s-worker-1"  = { id = 111, cpu = 2, sockets = 1, cpu_type = "x86-64-v2-AES", memory = 2048, ip = "192.168.30.131", order = 2, delay = 0, root_disk_size = 32, data_disk_size = 15, add_data_disk = true }
    "k3s-worker-2"  = { id = 112, cpu = 2, sockets = 1, cpu_type = "x86-64-v2-AES", memory = 2048, ip = "192.168.30.132", order = 2, delay = 0, root_disk_size = 32, data_disk_size = 15, add_data_disk = true }
  }
}

variable "proxmox_api_token" {
  description       = "Opentofu-bot's API Token"
  type              = string
  sensitive         = true
}

variable "proxmox_api_url" {
  description       = "Proxmox API URL"
  type              = string
  default           = "https://192.168.30.50:8006/api2/json"
}

variable "proxmox_ssh_port" {
  description       = "Proxmox SSH PORT"
  type              = number
  default           = 22
}

variable "proxmox_ssh_user" {
  description       = "Proxmox SSH User"
  type              = string
  default           = "root"
}

variable "proxmox_ssh_address" {
  description       = "Proxmox SSH address"
  type              = string
  default           = "192.168.30.50"
}

variable "proxmox_node" {
  description       = "Proxmox node name (e.g., pve)"
  type              = string
  default           = "pve1"
}

variable "keyboard" {
  description       = "Keyboard Layout"
  type              = string
  default           = "en-us"
}

variable "template_vm_id" {
  description       = "ID of the VM template to clone"
  type              = number
  default           = 9000
}

variable "template_node_name" {
  description       = "Template node name (e.g., pve)"
  type              = string
  default           = "pve1"
}

variable "datastore_id" {
  description       = "Proxmox Stockage name"
  type              = string
  default           = "local-lvm"
}

variable "network_bridge" {
  description       = "Bridge name"
  type              = string
  default           = "vmbr0"
}

variable "ssh_public_key" {
  description = "The public SSH key string to be injected into the VM's authorized_keys for user access."
  type        = string
  sensitive   = true
}

variable "user_password_hash" {
  description = "User Password"
  type        = string
  sensitive   = true
}
