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
    user_password   = string
  }))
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
