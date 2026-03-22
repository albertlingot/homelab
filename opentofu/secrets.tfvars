# --- AUTHENTICATION & ENDPOINT ---
proxmox_api_url         = "https://192.168.30.50:8006/api2/json"
proxmox_api_token       = "OpenTofu@pve!tofu-key=6f6c10f4-4a99-47aa-848d-ac2991abfa9b"

# --- INFRASTRUCTURE SETTINGS ---
proxmox_node            = "pve1"
template_vm_id          = 9000
datastore_id            = "local-lvm"
network_bridge          = "vmbr0"
keyboard                = "fr"


# --- SSH ACCESS ---
ssh_public_key          = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFbDghcmb0Bxb12ChqdQpDRLnc+Z7cUFs0LA+RapK6mI SSH keys" 

# --- NODES CONFIGURATION ---
k3s_nodes = {
    "k3s-master-tofu"   = {
        id              = 110
        cpu             = 2
        sockets         = 1
        cpu_type        = "x86-64-v2-AES"
        memory          = 4096
        ip              = "192.168.30.130"
        order           = 1
        delay           = 60
        root_disk_size  = 16
        data_disk_size  = 0
        add_data_disk   = false
    }
    "k3s-worker-1-tofu" = {
        id              = 111
        cpu             = 2
        sockets         = 1
        cpu_type        = "x86-64-v2-AES"
        memory          = 2048
        ip              = "192.168.30.131"
        order           = 2
        delay           = 0
        root_disk_size  = 16
        data_disk_size  = 15
        add_data_disk   = true
    }
    "k3s-worker-2-tofu" = {
        id              = 112
        cpu             = 2
        sockets         = 1
        cpu_type        = "x86-64-v2-AES"
        memory          = 2048
        ip              = "192.168.30.132"
        order           = 2
        delay           = 0
        root_disk_size  = 16
        data_disk_size  = 15
        add_data_disk   = true
    }
}
