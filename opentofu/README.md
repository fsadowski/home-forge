# OpenTofu

Provisioning: creates VMs on a Hypervisor and bootstraps them, so Host Configuration can take over. Terms are defined in [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md) and [`GLOSSARY.md`](GLOSSARY.md).

OpenTofu manages VMs only. The Hypervisor's network, storage, users, and VM Templates are set up by hand, following the [runbooks](#before-the-first-run). Why is in [0005. Run VM Hosts on Proxmox, configured by hand](../docs/adr/0005-run-vm-hosts-on-proxmox.md), and why OpenTofu is in [0004. Use OpenTofu, not Terraform](../docs/adr/0004-use-opentofu-not-terraform.md).

It currently creates one VM on `pve-prd-01`: `tofu-test`, which proves the setup works. It is temporary, it is not a Host, and the first real VM Host replaces it.

## Layout

| Path                       | Purpose                                           |
| -------------------------- | ------------------------------------------------- |
| `versions.tf`              | OpenTofu and provider versions                    |
| `.terraform.lock.hcl`      | Provider checksums, written by `tofu init`        |
| `encryption.tf`            | Encryption of the state and saved plans           |
| `providers.tf`             | The Proxmox provider                              |
| `variables.tf`             | Input variables                                   |
| `tofu-test.tf`             | The temporary test VM                             |
| `.env.example`             | Example secrets and connection settings           |
| `terraform.tfvars.example` | Example addresses and Service User                |
| `docs/runbooks/`           | Procedures for Provisioning that are done by hand |

## Before the first run

1. [Build the VM Template](docs/runbooks/build-vm-template.md).
2. [Create the Proxmox API token](docs/runbooks/create-proxmox-api-token.md), which also creates `.env`.
3. Fill in the rest of `.env`: the endpoint and the state passphrase.
4. Copy `terraform.tfvars.example` to `terraform.tfvars`, and replace every placeholder.

Both files are gitignored and exist only on the Workstation.

## Usage

Run every command from this directory. OpenTofu does not read `.env` itself, so load it once in each shell:

```sh
set -a; . ./.env; set +a
```

Every program started from that shell can read the secrets, so close it when you are done.

Install the provider, the first time and after its version changes:

```sh
tofu init
```

Preview a change and save the plan, then apply exactly that plan:

```sh
tofu plan -out=tfplan
tofu apply tfplan
```

Check that the VM is bootstrapped. The command prints `root`, with no password prompt:

```sh
ssh <service-user>@<address> sudo -n whoami
```

`tofu destroy` deletes every VM in the state, with its disks. A VM that is created again has new SSH host keys, so remove the old ones first with `ssh-keygen -R <address>`.

## State

The state is a local file, `terraform.tfstate`, encrypted with the passphrase in `.env`. It is gitignored. OpenTofu refuses to write the state or a saved plan unencrypted.

- **Back up the state** somewhere private after each apply. Without it, OpenTofu no longer knows which VMs it manages.
- **Keep a copy of the passphrase** off the Workstation. Without it, neither the state nor its backups can be read.

## The certificate is not checked

`PROXMOX_VE_INSECURE` is `true`, because the Hypervisor's certificate is self-signed. The connection is encrypted, but OpenTofu does not check that it is talking to the Hypervisor. Someone who can intercept traffic on the LAN could capture the API token, which can change or delete every VM on the Hypervisor. If that may have happened, [replace the token](docs/runbooks/create-proxmox-api-token.md#replace-the-token).

## Validation

`tofu init` needs a passphrase of at least 16 characters, even when there is no state to read. For checks without `.env`, any value works:

```sh
export TF_VAR_state_passphrase=dummy-passphrase-for-checks
tofu init -backend=false
tofu fmt -check -recursive
tofu validate
```

Use a separate shell for this, so the dummy value never encrypts real state.
