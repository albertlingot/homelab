terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.111.1"
    }
    talos = {
      source  = "siderolabs/talos"
      version = "0.11.0"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_api_url
  api_token = var.proxmox_api_token
  insecure  = true

  # --- BLOC SSH ---
  ssh {
    agent    = true
    username = var.proxmox_ssh_user

    node {
      port    = var.proxmox_ssh_port
      name    = var.proxmox_node
      address = var.proxmox_ssh_address
    }
    #    private_key   = file(var.proxmox_private_key_file)
  }
}
