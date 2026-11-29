# Ansible

Host Configuration: configures the operating system of existing Hosts. Terms are defined in [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md).

Ansible takes over after Bootstrap, once a Host is reachable over SSH as the Service User. VM Hosts are created and bootstrapped by Provisioning (`opentofu/`), and Physical Hosts are bootstrapped by hand, as [Bootstrap a Physical Host](docs/runbooks/bootstrap-physical-host.md) describes. The Hypervisors and the Workstation are not Hosts, so Ansible does not configure them.

Hosts run Ubuntu 26.04 LTS. The `common` role stops on any other release.

## Layout

| Path                                | Purpose                                                        |
| ----------------------------------- | -------------------------------------------------------------- |
| `ansible.cfg`                       | Project configuration, loaded only when Ansible runs from here |
| `inventory/home-forge.example.yaml` | Example inventory                                              |
| `inventory/group_vars/all.yaml`     | Variables for every Host                                       |
| `playbooks/`                        | Playbooks, one per purpose                                     |
| `roles/`                            | Roles used by the playbooks                                    |
| `docs/runbooks/`                    | Procedures for Host Configuration that are repeated by hand    |

## Inventory

Every Host is in two groups: one for its Host Type and one for its Environment.

| Group          | Hosts            |
| -------------- | ---------------- |
| `docker_hosts` | Docker Hosts     |
| `prd`          | Production Hosts |

A new group is added with the first Host that needs it. Host names follow the [Host naming convention](../docs/host-naming.md).

Only `*.example.yaml` inventories are committed, with placeholder values only. When a Host or group is added, update the example in the same change. Addresses come from the [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) documentation range, such as `192.0.2.10`.

`group_vars/all.yaml` sets `ansible_python_interpreter` to `/usr/bin/python3`, so Ansible uses the system Python on every Host instead of discovering one.

## Playbooks

| Playbook      | Hosts | What it does                                                                            |
| ------------- | ----- | --------------------------------------------------------------------------------------- |
| `common.yaml` | `all` | Applies the [`common`](#common), [`sshd`](#sshd), and [`admin_user`](#admin_user) roles |

## Roles

### common

The baseline every Host gets. It checks that the Host runs Ubuntu 26.04 LTS, then installs the packages listed in `roles/common/vars/main.yaml`:

- `common`: installed on every Host
- One list per OS family, keyed by the `ansible_facts['os_family']` fact, for example `Debian`. A Host whose OS family has no list gets only the common packages.

To add a package, add it to the matching list.

### sshd

Hardens the SSH daemon. It writes one drop-in, `/etc/ssh/sshd_config.d/00-home-forge.conf`, from the settings in `roles/sshd/vars/main.yaml`, where each setting carries its reason. In short: key login only, no root login, no agent or X11 forwarding, and only members of the `ssh-users` group may log in.

- **Before it changes anything,** it checks that the Service User, `ansible_user`, has an authorized key, and adds it to `ssh-users`. A Host that has not finished Bootstrap fails here instead of being locked out.
- **The drop-in wins** over cloud-init's `50-cloud-init.conf` and the cloud image's `60-cloudimg-settings.conf`, because sshd keeps the first value it reads and `00-` sorts first.
- **Each write is checked twice:** `sshd -t` validates the file before it is put in place, and `sshd -T` then confirms every setting is the one sshd uses. The second check is skipped in check mode.
- **sshd is reloaded, not restarted,** so open sessions stay up.

Crypto algorithms, the port, and TCP forwarding are left at their defaults on purpose; the template explains why.

Whoever holds the Service User's private key is root on every Host. Keep it only on the Workstation, with a passphrase or on a hardware key.

#### Locked out

If a change leaves a Host unreachable over SSH, log in at its console: the Proxmox console for a VM Host, or a keyboard and screen for a Physical Host. Remove `/etc/ssh/sshd_config.d/00-home-forge.conf`, run `sudo systemctl reload ssh`, and fix the cause in the repository before running the playbook again.

### admin_user

Manages the Admin User, the owner's personal account. It runs after `sshd`, which creates the `ssh-users` group.

Its name and keys are personal, so they are set in the gitignored inventory, as `inventory/home-forge.example.yaml` shows:

| Variable                   | Required | Meaning                                                |
| -------------------------- | -------- | ------------------------------------------------------ |
| `admin_user_name`          | yes      | The account name                                       |
| `admin_user_public_keys`   | yes      | Every key that may log in; any other key is removed    |
| `admin_user_password_hash` | no       | A password hash, used only when the account is created |

- **Groups:** the account is added to `ssh-users`, so it may log in, and to `sudo`, which gives sudo with a password. It is never removed from another group.
- **Keys:** `~/.ssh/authorized_keys` is written in full from `admin_user_public_keys`.
- **Left alone on an existing account:** the password, the shell, and the home directory.
- **A new account** gets `/bin/bash`, and a password only if `admin_user_password_hash` is set. Without one it cannot use sudo until a password is set.

## Usage

Run every command from this directory, so that `ansible.cfg` is loaded. Ansible reads `ansible.cfg` from the current directory and does not search parent directories.

Preview a change with check mode first, and add `--diff` to see what would change:

```sh
ansible-playbook -i inventory/home-forge.example.yaml playbooks/common.yaml --check --diff
```

Apply it once the preview looks right:

```sh
ansible-playbook -i inventory/home-forge.example.yaml playbooks/common.yaml
```

To limit a run to one Host or group, add `--limit`, for example `--limit srv-prd-dkr-01`.

## Validation

```sh
ansible-lint
ansible-playbook -i inventory/home-forge.example.yaml --syntax-check playbooks/common.yaml
```
