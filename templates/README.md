# Creating a Debian 12 Cloud-init template in Proxmox

This document helps create cloud-init templates in order to create virtual machine fast. It will help 
deploy virtual machines in seconds instead of hours.

## Prerequisities

Before starting, please ensure that you have : 
- A running Proxmox VE
- SSH acces to the Proxmox host

## Step 1: Create Cloud-init image Storage Directory

Organizing cloud-init images in a dedicated directory : 

```bash
mkdir -p /var/lib/vz/template/iso/cloud-init
```

##
