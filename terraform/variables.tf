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
