# Creating a Debian 12 Cloud-init template in Proxmox

This repository manages the lifecycle of Debian 12 Cloud-Init templates on Proxmox. 
The preferred method is using **OpenTofu**, but manual steps are documented for reference.

## Prerequisities

Before starting, please ensure that you have : 
- A running Proxmox VE
- SSH acces to the Proxmox host

## 🚀 Opentofu way

This method is automated, repeatable, and manages the image download itself.

```bash
tofu init
tofu plan -var-file="secret.tfvars"
tofu apply -var-file="secret.tfvars"
```

## 📚 The Manual way 

Manual template recreation

### Step 1: Create Cloud-init image Storage Directory
Organizing cloud-init images in a dedicated directory : 

```bash
mkdir -p /var/lib/vz/template/iso/cloud-init
```

### Downloading Official Cloud-init images

Download the latest Debian 12 cloud-init image:
```bash
cd /var/lib/vz/template/iso/cloud-init/debian
wget https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2
wget https://cloud.debian.org/images/cloud/bookworm/latest/SHA512SUMS
sha512sum -c SHA512SUMS --ignore-missing
```

The generic Cloud image is optimized for virtualized environments, smaller size with hardware 
drivers excluded.

### Creating the VM Template

#### Create the Virtual Machine

```bash
qm create 9000 \
  --name debian-12-template \
  --memory 2048 \
  --cores 1 \
  --net0 virtio,bridge=vmbr0 \
  --ostype l26 \
  --cpu cputype=host
```

#### Import and Configure the Disk

```bash
qm importdisk 9000 /var/lib/vz/template/iso/cloud-init/debian/debian-12-genericcloud-amd64.qcow2
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot c --bootdisk scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --ipconfig0 ip=dhcp
qm set 9000 --agent enabled=1
```

#### Create the Template

```bash
qm template 9000
```

The cloud init configuration will be passed by OpenTofu.
