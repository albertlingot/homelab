# Deploying a simple Linux VM to my Proxmox server

In order to learn automation and Infrastructure as Code, I decided to use OpenTofu in order to 
create in a declarative way my VMs on my Proxmox server. I could have used Terraform but I wanted to 
stick with Opensource programs.

## Prerequities
Before starting, ensure you have:
- Proxmox VE installed and accessible,
- VM template already created (see related post: )
- OpenTofu installed on your local machine (v1.0+)
- API token to access Proxmox API

## To run this Terraform config

```bash
tofu init
tofu plan
tofu apply
```
