variable "proxmox_api_token" {
  description = "Opentofu-bot's API Token"
  type = string
  sensitive = true
}

variable "proxmox_api_url" {
  description = "Proxmox API URL"
  type = string
  default = "https://192.168.30.50:8006/api2/json"
}

variable "proxmox_node" {
  description = "Proxmox node name (e.g., pve)"
  type        = string
  default     = "pve"
}

variable "template_vm_id" {
  description = "ID of the VM template to clone"
  type        = number
  default     = 9000
}

variable "vm_count" {
  description = "Number of VMs to create"
  type        = number
  default     = 1

  validation {
    condition     = var.vm_count > 0 && var.vm_count <= 5
    error_message = "VM count must be between 1 and 5"
  }
}

variable "vm_cores" {
  description = "Number of CPU cores per VM"
  type        = number
  default     = 1
}

variable "vm_memory" {
  description = "Memory in MB per VM"
  type        = number
  default     = 2048
}

variable "vm_disk_size" {
  description = "Disk size (e.g., 32G)"
  type        = string
  default     = "32G"
}
