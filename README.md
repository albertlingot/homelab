# homelab

I am Kubernetes curious so I decided to design my homelab centered around Kubernetes.

## Goals

I have two main goals for this setup : 

- Declarative, reproducible and automated
The main goal here is to have everything declared in a single git repository and be able to bootstrap from nothing to a fully operational setup.

I also want to use [Infrastructure as Code](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/infrastructure-as-code)to create the Kubernetes Cluster, [Ansible](https://docs.ansible.com/projects/ansible/latest/getting_started/introduction.html) to configure the newly created infrastructure and [GitOps](https://about.gitlab.com/topics/gitops/) to populate it with all my services automatically from my repo.

- Documentation

I want to write a documentation that explains everything in order for the future me can understand what's going on.


## Tech Stack

Most of these tech choices have been made because I wanted to use them.

- OS : [Talos OS](https://www.talos.dev/), I started with debian but using a light-weighted OS for Kubernetes has interested me since it is not using a Shell, a package Manager and a ssh daemon.

- [OpenTofu](https://opentofu.org/) to provision my VMs on Proxmox. I chose to use Opentofu instead of Terraform because of Licensing issues with terraform and I wanted it ot be fully opensource. Opentofu uses the same syntax as Terraform. 

- [Cilium](https://cilium.io/), one tool for multiple use. It replaces kube-proxy, Metallb and Traefik for example (those were my primarly chose before deciding to use cilium). I also wanted to use Gateway API instead of Ingress.

- [ArgoCD](https://argo-cd.readthedocs.io/en/stable/) for GitOps. It seems that ArgoCD is the tool that is used in enterprise and I wanted to learn it.

- Renovate to keep dependencies up-to-date

- Sanoid, Syncoid and Kopia for backup archive management.

- Longhorn on NVMEs for persistent storage.

- [Authentik](https://goauthentik.io/) as an identity provider and SSO platform.

## Summary

- [Talos Linux on Proxmox with Opentofu](opentofu/README.md)

- [Kubernetes Infrastructure](kubernetes/README.md)
