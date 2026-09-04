variable "k8s_nodes" {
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
    is_controlplane = bool
    encryption      = bool
  }))
}

variable "proxmox_ssh_port" {
  description = "Proxmox SSH PORT"
  type        = number
  default     = 22
}

variable "proxmox_ssh_user" {
  description = "Proxmox SSH User"
  type        = string
  default     = "root"
}

variable "proxmox_ssh_address" {
  description = "Proxmox SSH address"
  type        = string
  default     = "192.168.30.50"
}

variable "proxmox_api_token" {
  description = "Opentofu-bot's API Token"
  type        = string
  sensitive   = true
}

variable "proxmox_api_url" {
  description = "Proxmox API URL"
  type        = string
  default     = "https://192.168.30.50:8006/api2/json"
}

variable "proxmox_node" {
  description = "Proxmox node name (e.g., pve)"
  type        = string
  default     = "pve1"
}

variable "talos_version" {
  description = "Talos version"
  type        = string
  default     = "1.13.9"
}

variable "talos_image_factory_id" {
  description = "Talos image factory id"
  type        = string
  default     = "88d1f7a5c4f1d3aba7df787c448c1d3d008ed29cfb34af53fa0df4336a56040b"
}

variable "image_datastore_id" {
  description = "Proxmox Stockage name"
  type        = string
  default     = "local"
}

variable "vm_datastore_id" {
  description = "Proxmox Stockage name"
  type        = string
  default     = "local-lvm"
}

variable "network_bridge" {
  description = "Bridge name"
  type        = string
  default     = "vmbr0"
}

variable "keyboard" {
  description = "Keyboard Layout"
  type        = string
  default     = "en-us"
}


variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.37.0"
}

variable "cluster_name" {
  description = "Cluster name"
  type        = string
  default     = "cluster1"
}

variable "cluster_vip" {
  description = "Cluster VIP"
  type        = string
  default     = "192.168.30.51"
}
