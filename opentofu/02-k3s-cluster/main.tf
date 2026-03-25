resource "proxmox_virtual_environment_file" "cloud_config" {
  content_type = "snippets"
  datastore_id = "local"
  node_name    = var.proxmox_node

  source_raw {
    data = <<EOF
#cloud-config
package_update: true
packages:
  - qemu-guest-agent
  - sudo

runcmd:
  - systemctl enable qemu-guest-agent
  - systemctl start qemu-guest-agent
  - /usr/sbin/usermod -aG sudo yoda
EOF
    file_name = "k3s-cloud-config.yaml"
  }
}

resource "proxmox_virtual_environment_vm" "k3s-nodes" {
  for_each = var.k3s_nodes

  # VM Configuration
  name                  = each.key
  vm_id                 = each.value.id
  node_name             = var.proxmox_node
  description           = "Nodes VM created by OpenTofu on ${timestamp()}"

  keyboard_layout       = var.keyboard
  scsi_hardware         = "virtio-scsi-single"

  agent {
    enabled             = true
    timeout             = "10m"
  }

  startup {
    order               = each.value.order
    up_delay            = each.value.delay
    down_delay          = 60
  }

  # Clone from Template
  clone {
    vm_id               = var.template_vm_id
    full                = true
    datastore_id        = var.datastore_id
    node_name           = var.template_node_name
  }
  
  cpu {
    cores               = each.value.cpu
    sockets             = each.value.sockets
    type                = each.value.cpu_type
  }

  memory {
    dedicated           = each.value.memory
  }

  network_device {
      bridge            = var.network_bridge
      model             = "virtio"
      firewall          = true
  }

  disk {
      datastore_id      = var.datastore_id
      interface         = "scsi0"
      iothread          = true
      discard           = "on"
      size              = each.value.root_disk_size
  }

  dynamic "disk" {
    for_each            = each.value.add_data_disk ? [1] : []
    content {
      datastore_id      = var.datastore_id
      interface         = "scsi1"
      iothread          = true
      discard           = "on"
      size              = each.value.data_disk_size
    }
  }

  initialization {
    datastore_id        = var.datastore_id
    vendor_data_file_id   = proxmox_virtual_environment_file.cloud_config.id

    user_account {
      username          = "yoda"
      keys              = [var.ssh_public_key]
      password          = each.value.user_password
    }
    
    ip_config {
      ipv4 {
        address         = "${each.value.ip}/24"
        gateway         = "192.168.30.1"
      }
    }
  }
}
