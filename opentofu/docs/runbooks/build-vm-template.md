# Build a VM Template

Builds the VM Template that OpenTofu clones, from Ubuntu's official cloud image. Terms are defined in [`GLOSSARY-MAP.md`](../../../GLOSSARY-MAP.md) and [`GLOSSARY.md`](../../GLOSSARY.md).

The image is not modified. Cloud-init sets up each clone on its first boot, and Host Configuration does the rest.

| Setting         | Value                                                              |
| --------------- | ------------------------------------------------------------------ |
| Hypervisor      | `pve-prd-01`                                                       |
| VM ID           | `9000`                                                             |
| Name            | `ubuntu-2604-20261129`                                             |
| Ubuntu release  | 26.04 LTS, `release-20261129`                                      |
| Image's SHA-256 | `28e6cfe70a195c262710462f8047639f7948b48adcb4a3f1417fe1a53850ab6d` |

## Before you start

- A root shell on the Hypervisor. Importing a disk from a file path is limited to root.
- About 1 GB free in `/var/tmp` on the Hypervisor, for the download.
- VM ID `9000` is free: `qm status 9000` reports that the VM does not exist.

## Steps

Run every command on the Hypervisor, in one shell.

1. Download the image:

   ```sh
   cd /var/tmp
   wget https://cloud-images.ubuntu.com/releases/26.04/release-20261129/ubuntu-26.04-server-cloudimg-amd64.img
   ```

2. Check it against the pinned checksum. Stop unless it prints `OK`:

   ```sh
   echo '28e6cfe70a195c262710462f8047639f7948b48adcb4a3f1417fe1a53850ab6d  ubuntu-26.04-server-cloudimg-amd64.img' | sha256sum --check
   ```

3. Create the VM. Ubuntu's cloud images need the `virtio-scsi-pci` controller:

   ```sh
   qm create 9000 --name ubuntu-2604-20261129 --ostype l26 --cores 2 --memory 2048 --scsihw virtio-scsi-pci --net0 virtio,bridge=vmbr0
   ```

4. Import the image as its disk, and boot from that disk only:

   ```sh
   qm set 9000 --scsi0 local-lvm:0,import-from=/var/tmp/ubuntu-26.04-server-cloudimg-amd64.img
   qm set 9000 --boot order=scsi0
   ```

5. Add the cloud-init drive, and the serial console that many cloud images need:

   ```sh
   qm set 9000 --ide2 local-lvm:cloudinit
   qm set 9000 --serial0 socket --vga serial0
   ```

6. Convert it to a template. Do not start it first: a first boot creates a machine ID and SSH host keys, which every clone would then share.

   ```sh
   qm template 9000
   ```

7. Check the result. The output includes `template: 1`, `scsi0` on `local-lvm`, and `ide2` with a `cloudinit` volume:

   ```sh
   qm config 9000
   ```

8. Delete the download:

   ```sh
   rm /var/tmp/ubuntu-26.04-server-cloudimg-amd64.img
   ```

## Move to a newer image

A newer image is a new VM Template with the next free VM ID in `9000`–`9099`, not a change to this one. VM IDs are unique across both Hypervisors, as the [Host naming convention](../../../docs/host-naming.md#vm-ids) requires.

1. Choose a dated release from [Ubuntu's list](https://cloud-images.ubuntu.com/releases/26.04/), not `release/`, whose contents change.

2. On the Workstation, in an empty directory, download the release's checksums and verify their signature. `<release>` stands for the directory's name, such as `release-20261129`. The keyring comes with Ubuntu's `ubuntu-keyring` package:

   ```sh
   curl -fsSLO https://cloud-images.ubuntu.com/releases/26.04/<release>/SHA256SUMS
   curl -fsSLO https://cloud-images.ubuntu.com/releases/26.04/<release>/SHA256SUMS.gpg
   gpgv --keyring /usr/share/keyrings/ubuntu-cloudimage-keyring.gpg SHA256SUMS.gpg SHA256SUMS
   ```

   Continue only if it reports a good signature.

3. In a pull request, update the VM ID, the name, the release, and the checksum everywhere in this runbook. The checksum is on the `ubuntu-26.04-server-cloudimg-amd64.img` line of `SHA256SUMS`.

4. Follow the steps above.

## If it goes wrong

Until a VM has been cloned from it, the VM Template can be deleted and built again. Check the ID first, because this deletes the VM and its disks:

```sh
qm config 9000
qm destroy 9000
```

## References

- [Proxmox VE: Cloud-Init Support](https://pve.proxmox.com/wiki/Cloud-Init_Support)
- [`qm` manual](https://pve.proxmox.com/pve-docs/qm.1.html)
