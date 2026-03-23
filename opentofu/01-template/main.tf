resource "proxmox_virtual_environment_download_file" "debian_cloud_image" {
  content_type              = "iso"
  datastore_id              = var.image_datastore_id
  node_name                 = var.proxmox_node
  url                       = var.cloud_init_image_url 
  file_name                 = "debian-12-cloudimage.img"
}

resource "proxmox_virtual_environment_vm" "debian_template" {
  name                      = var.template_name
  description               = "Debian 12 template create by OpenTofu"
  vm_id                     = var.template_id 
  node_name                 = var.proxmox_node
  template                  = true

  cpu {
    cores                   = var.template_cpu
    type                    = "host"
  }

  memory {
    dedicated               = var.template_memory
  }

  network_device {
    bridge                  = var.network_bridge
    model                   = "virtio"
  }

  disk {
    datastore_id            = var.datastore_id
    file_id                 = proxmox_virtual_environment_download_file.debian_cloud_image.id
    interface               = "scsi0"
    iothread                = true
    discard                 = "on"
    size                    = 10
  }

  scsi_hardware = "virtio-scsi-single"

  # On initialise le disque Cloud-Init sur le template
  initialization {
    datastore_id = var.datastore_id
  }
}
