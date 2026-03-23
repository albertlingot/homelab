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

variable "cloud_init_image_url" {
  description       = "Cloud init image URL"
  type              = string
  default           = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2"
}

variable "template_id" {
  description       = "ID of the VM template to create"
  type              = number
  default           = 9000
}

variable "template_node_name" {
  description       = "Template node name (e.g., pve)"
  type              = string
  default           = "pve1"
}

variable "template_name" {
  description       = "Template's name"
  type              = string
  default           = "debian-template"
}

variable "template_memory" {
  description       = "Template memory"
  type              = number
  default           = 2048
}

variable "template_cpu" {
  description       = "Template cpu"
  type              = number
  default           = 1
}

variable "network_bridge" {
  description       = "Network bridge"
  type              = string
  default           = "vmbr0"
}

variable "image_datastore_id" {
    description     = "Image storage in Proxmox"
    type            = string
    default         = "local"
}

variable "datastore_id" {
    description     = "Proxmox storage of the template"
    type            = string
    default         = "local-lvm"
}
