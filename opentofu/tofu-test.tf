# Temporary: proves that OpenTofu can create, bootstrap, and destroy a VM. The
# first real VM Host replaces it. It is not a Host, so its name and VM ID are
# outside the Host naming convention on purpose.
resource "proxmox_virtual_environment_vm" "tofu_test" {
  name        = "tofu-test"
  description = "Temporary test VM, managed by OpenTofu from home-forge."
  node_name   = "pve-prd-01"
  vm_id       = 9900
  on_boot     = false

  # The VM Template, built by hand: docs/runbooks/build-vm-template.md
  clone {
    vm_id = 9000
    full  = true
  }

  # The cloud image does not include the guest agent. Without it, a clean
  # shutdown is not guaranteed, so destroy stops the VM instead.
  agent {
    enabled = false
  }
  stop_on_destroy = true

  operating_system {
    type = "l26"
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 2048
  }

  # The same interface as the VM Template's disk, so this grows the cloned disk
  # instead of adding a second one.
  disk {
    interface    = "scsi0"
    datastore_id = "local-lvm"
    size         = 20
    discard      = "on"
  }

  network_device {
    bridge = "vmbr0"
  }

  serial_device {}

  vga {
    type = "serial0"
  }

  # Bootstrap: the image's default user becomes the Service User.
  initialization {
    datastore_id = "local-lvm"

    user_account {
      username = var.service_user_name
      keys     = [trimspace(var.service_user_public_key)]
    }

    ip_config {
      ipv4 {
        address = var.tofu_test_ipv4_address
        gateway = var.ipv4_gateway
      }
    }

    dns {
      servers = var.dns_servers
    }
  }
}
