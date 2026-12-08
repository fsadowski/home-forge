terraform {
  # The exact version is pinned in ../mise.toml.
  required_version = "~> 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.125.1"
    }
  }
}
