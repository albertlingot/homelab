resource "proxmox_download_file" "talos_image" {
  content_type            = "iso"
  datastore_id            = var.image_datastore_id
  node_name               = var.proxmox_node
  url                     = "https://factory.talos.dev/image/${var.talos_image_factory_id}/v${var.talos_version}/nocloud-amd64.raw.xz"
  decompression_algorithm = "zst"
  file_name               = "talos-v${var.talos_version}-nocloud-amd64.img"
  overwrite               = false
}

resource "proxmox_virtual_environment_vm" "k8s_nodes" {
  for_each = var.k8s_nodes

  # VM Configuration
  name            = each.key
  vm_id           = each.value.id
  node_name       = var.proxmox_node
  tags            = ["opentofu", "talos"]
  stop_on_destroy = true
  on_boot         = true

  # Enable the VirtIO SCSI Single Controller for iothread support
  scsi_hardware = "virtio-scsi-single"

  agent {
    enabled = true
    timeout = "10m"
  }

  startup {
    order      = each.value.order
    up_delay   = each.value.delay
    down_delay = 60
  }

  cpu {
    cores   = each.value.cpu
    sockets = each.value.sockets
    type    = each.value.cpu_type
  }

  memory {
    dedicated = each.value.memory
    floating  = each.value.memory_floating
  }

  network_device {
    bridge   = var.network_bridge
    model    = "virtio"
    firewall = true
  }

  disk {
    datastore_id = var.vm_datastore_id
    interface    = "scsi0"
    iothread     = true
    discard      = "on"
    file_id      = proxmox_download_file.talos_image.id
    size         = each.value.root_disk_size
  }

  dynamic "disk" {
    for_each = each.value.add_data_disk ? [1] : []
    content {
      datastore_id = var.vm_datastore_id
      interface    = "scsi1"
      iothread     = true
      discard      = "on"
      size         = each.value.data_disk_size
    }
  }

  initialization {
    datastore_id = var.vm_datastore_id

    ip_config {
      ipv4 {
        address = "${each.value.ip}/24"
        gateway = var.network_gateway
      }
    }
  }
}

resource "talos_machine_secrets" "machine_secrets" {
  talos_version = "v${var.talos_version}"
}

locals {
  node_ips                = [for node in var.k8s_nodes : node.ip]
  controlplane_ips        = [for node in var.k8s_nodes : node.ip if node.is_controlplane]
  install_image           = "factory.talos.dev/installer/${var.talos_image_factory_id}:v${var.talos_version}"
  primary_control_node_ip = local.controlplane_ips[0]
  cluster_endpoint        = "https://${var.cluster_vip}:6443"
}

data "talos_client_configuration" "client_config" {
  cluster_name         = var.cluster_name
  client_configuration = talos_machine_secrets.machine_secrets.client_configuration
  endpoints            = local.controlplane_ips
  nodes                = local.node_ips
}

# Controlplane Config
data "talos_machine_configuration" "control_machine_config" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = local.cluster_endpoint
  machine_type       = "controlplane"
  machine_secrets    = talos_machine_secrets.machine_secrets.machine_secrets
  kubernetes_version = "v${var.kubernetes_version}"
  talos_version      = "v${var.talos_version}"

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/sda"
          image = local.install_image
        }
        network = {
          nameservers = var.network_nameservers
          interfaces = [{
            interface = "eth0"
            vip       = { ip = var.cluster_vip }
          }]
        }

      }
      cluster = {
        network = {
          cni = { name = "none" }
        }
        proxy                          = { disabled = true }
        allowSchedulingOnControlPlanes = true
      }
    })
  ]
}

# Worker Config
data "talos_machine_configuration" "worker_machine_config" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = local.cluster_endpoint
  machine_type       = "worker"
  machine_secrets    = talos_machine_secrets.machine_secrets.machine_secrets
  kubernetes_version = "v${var.kubernetes_version}"
  talos_version      = "v${var.talos_version}"

  config_patches = [
    yamlencode({
      machine = {
        nodeLabels = {
          "node-role.kubernetes.io/worker" = "worker"
          "node.longhorn.io/create-default-disk" : "true"
        }
        install = {
          disk  = "/dev/sda"
          image = local.install_image
        }
        network = {
          nameservers = var.network_nameservers
        }
      }
      cluster = {
        network = {
          cni = { name = "none" }
        }
        proxy = { disabled = true }
      }
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "UserVolumeConfig"
      name       = "longhorn"

      provisioning = {
        diskSelector = {
          match = "disk.transport == 'virtio' && disk.size > 300u * GB && !system_disk"
        }

        minSize = "300GB"
        grow    = true
      }
    })
  ]
}

resource "talos_machine_configuration_apply" "machine_config_apply" {
  for_each                    = var.k8s_nodes
  depends_on                  = [proxmox_virtual_environment_vm.k8s_nodes]
  client_configuration        = talos_machine_secrets.machine_secrets.client_configuration
  machine_configuration_input = each.value.is_controlplane ? data.talos_machine_configuration.control_machine_config.machine_configuration : data.talos_machine_configuration.worker_machine_config.machine_configuration
  node                        = each.value.ip

  # Applies LUKS2 patch only if encryption == true for this node
  config_patches = each.value.encryption ? [
    yamlencode({
      machine = {
        systemDiskEncryption = {
          state = {
            provider = "luks2"
            keys     = [{ nodeID = {} }]
          }
          ephemeral = {
            provider = "luks2"
            keys     = [{ nodeID = {} }]
          }
        }
      }
    })
  ] : []
}

resource "talos_machine_bootstrap" "bootstrap" {
  depends_on           = [talos_machine_configuration_apply.machine_config_apply]
  client_configuration = talos_machine_secrets.machine_secrets.client_configuration
  node                 = local.primary_control_node_ip
  endpoint             = local.primary_control_node_ip
}


resource "talos_cluster_kubeconfig" "kubeconfig" {
  depends_on           = [talos_machine_bootstrap.bootstrap]
  client_configuration = talos_machine_secrets.machine_secrets.client_configuration
  node                 = local.primary_control_node_ip
}

output "talosconfig" {
  value     = data.talos_client_configuration.client_config.talos_config
  sensitive = true
}

output "kubeconfig" {
  value     = resource.talos_cluster_kubeconfig.kubeconfig.kubeconfig_raw
  sensitive = true
}

