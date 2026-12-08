# Create the Proxmox API token

Creates the Proxmox user, role, and API token that OpenTofu uses on a Hypervisor. Terms are defined in [`GLOSSARY-MAP.md`](../../../GLOSSARY-MAP.md).

The Hypervisors are standalone, so each one needs its own user, role, and token.

## What the token can do

The role is granted on three paths only:

| Path                            | Why                                                |
| ------------------------------- | -------------------------------------------------- |
| `/vms`                          | Clone the VM Template, and manage the VMs it makes |
| `/storage/local-lvm`            | Create VM disks                                    |
| `/sdn/zones/localnetwork/vmbr0` | Connect VMs to the bridge                          |

It cannot change the Hypervisor's network, storage, users, or permissions, and it has no shell on the Hypervisor.

It can change or delete **every** VM on the Hypervisor, including VM Templates and VMs that OpenTofu did not create. Granting the role on single VM IDs would be narrower, but Proxmox removes a VM's permissions when the VM is destroyed, so OpenTofu could not create it again.

## Steps

Run the commands in a root shell on the Hypervisor.

1. Create the user. It gets no password, so it cannot log in to the web interface:

   ```sh
   pveum user add tofu@pve --comment 'OpenTofu, from home-forge'
   ```

2. Create the role:

   ```sh
   pveum role add Provisioning --privs 'VM.Allocate VM.Audit VM.Clone VM.Config.CDROM VM.Config.CPU VM.Config.Cloudinit VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.PowerMgmt Datastore.AllocateSpace Datastore.Audit SDN.Use'
   ```

3. Grant the role on the three paths:

   ```sh
   pveum acl modify /vms --users tofu@pve --roles Provisioning
   pveum acl modify /storage/local-lvm --users tofu@pve --roles Provisioning
   pveum acl modify /sdn/zones/localnetwork/vmbr0 --users tofu@pve --roles Provisioning
   ```

4. Check the permissions. Only the three paths, and paths below them, are listed with privileges:

   ```sh
   pveum user permissions tofu@pve
   ```

5. Create the token. `--privsep 0` gives it the same permissions as the user, which exists only for this token:

   ```sh
   pveum user token add tofu@pve workstation --privsep 0
   ```

   The secret is shown once and cannot be read again.

6. On the Workstation, create `opentofu/.env`, readable only by you:

   ```sh
   install -m 0600 /dev/null opentofu/.env
   ```

   This empties the file if it already exists. Open it in an editor and add the token. Keep the single quotes, because the shell can treat `!` as a special character:

   ```sh
   PROXMOX_VE_API_TOKEN='tofu@pve!workstation=<secret>'
   ```

   The file is gitignored. Never commit the secret, and do not paste it into an issue or a chat.

## If OpenTofu reports a missing privilege

A `403` response names the path and the privilege that are missing. Add only that privilege to the role, and to step 2 in a pull request:

```sh
pveum role modify Provisioning --append 1 --privs '<privilege>'
```

## Replace the token

Do this if the secret may have leaked. The old secret stops working immediately:

```sh
pveum user token modify tofu@pve workstation --regenerate 1
```

Put the new secret in `opentofu/.env`.

## References

- [Proxmox VE: User Management](https://pve.proxmox.com/wiki/User_Management)
- [`bpg/proxmox` provider: authentication](https://github.com/bpg/terraform-provider-proxmox/blob/v0.125.1/docs/index.md)
