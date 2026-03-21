locals {
  nodes = {
    "k3s-master"   = { id = 110, cpu = var.vm_cores, ram = var.vm_memory, ip = "192.168.30.130", order = 1, delay = 60 }
    "k3s-worker-1" = { id = 111, cpu = var.vm_cores, ram = var.vm_memory, ip = "192.168.30.131", order = 2, delay = 0 }
    "k3s-worker-2" = { id = 112, cpu = var.vm_cores, ram = var.vm_memory, ip = "192.168.30.132", order = 2, delay = 0 }
  }
}

resource "proxmox_virtual_environment_cloned_vm" "k3s-nodes" {
  for_each = local.nodes

  # VM Configuration
  name                = each.key
  vm_id               = each.value.id
  node_name           = "pve1"
  description         = "Nodes VM created by OpenTofu on ${timestamp()}"

  startup {
    order             = each.value.order
    up_delay          = each.value.delay
    down_delay        = 60
  }

  # Clone from Template
  clone {
    source_vm_id      = var.template_vm_id
    full              = true
    target_datastore  = "local-lvm" 
    source_node_name  = "pve1"
  }
  
  cpu {
    cores             = each.value.cpu
  }

  memory {
    dedicated         = each.value.memory
  }



}
