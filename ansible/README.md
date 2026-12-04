# Ansible

Host Configuration: configures the operating system of existing Hosts. Terms are defined in [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md).

Ansible takes over after Bootstrap, once a Host is reachable over SSH as the Service User. VM Hosts are created and bootstrapped by Provisioning (`opentofu/`), and Physical Hosts are bootstrapped by hand, as [Bootstrap a Physical Host](docs/runbooks/bootstrap-physical-host.md) describes. The Hypervisors and the Workstation are not Hosts, so Ansible does not configure them.

Hosts run Ubuntu 26.04 LTS. The `preflight` role stops on any other release.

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
| `production`   | Production Hosts |

A new group is added with the first Host that needs it. Group names spell out the Host Type or Environment in full, such as `cluster_nodes` or `test`. The short codes, such as `prd`, belong to Host names, which follow the [Host naming convention](../docs/host-naming.md).

Only `*.example.yaml` inventories are committed, with placeholder values only. When a Host or group is added, update the example in the same change. Addresses come from the [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) documentation range, such as `192.0.2.10`.

`group_vars/all.yaml` sets `ansible_python_interpreter` to `/usr/bin/python3`, so Ansible uses the system Python on every Host instead of discovering one.

## Playbooks

`site.yaml` is the only playbook you run. Every run converges the whole Host, so drift anywhere is caught; narrow a run with `--limit` and `--tags`, as [Run a playbook](#run-a-playbook) shows.

| Playbook           | Hosts          | What it does                                                                                                                                                  |
| ------------------ | -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `site.yaml`        | `all`          | Imports `baseline.yaml`, then one playbook per Host Type                                                                                                      |
| `baseline.yaml`    | `all`          | The Baseline: applies the [`preflight`](#preflight), [`packages`](#packages), [`sshd`](#sshd), [`admin_user`](#admin_user), and [`nftables`](#nftables) roles |
| `docker-host.yaml` | `docker_hosts` | Applies the [`docker`](#docker) role                                                                                                                          |

Each role is tagged with its own name. `preflight` is tagged `always`, so the OS check runs whatever tags are chosen.

## Roles

### preflight

Checks that the Host runs Ubuntu 26.04 LTS, and stops the run before anything changes if it does not. It runs first, and with every tag.

### packages

Installs the packages the Baseline needs that no other role installs. A package a role depends on is installed by that role instead. The lists are in `roles/packages/vars/main.yaml`, each package with its reason:

- `common`: installed on every Host
- One list per OS family, keyed by the `ansible_facts['os_family']` fact, for example `Debian`. A Host whose OS family has no list gets only the common packages.

To add a package, add it to the matching list. A package removed from a list stays installed on the Hosts that have it.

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

### nftables

The inbound firewall. It writes `/etc/nftables.conf` from `roles/nftables/templates/nftables.conf.j2` and loads it with `nftables.service`. It runs last, so SSH access is complete before the firewall tightens. Why plain nftables, and why a table of its own, is in [ADR 0001](docs/adr/0001-manage-the-firewall-with-plain-nftables.md).

- **Inbound is dropped by default.** Allowed: replies to the Host's own traffic, loopback, the ICMPv6 that IPv6 needs, ping, and SSH from `nftables_ssh_sources`. SSH is opened on the Host's `ansible_port`, 22 by default, so the firewall and the connection always agree on the port. Drops are silent, with a counter.
- **Outbound is allowed. Forwarding is dropped,** which also drops Docker's and k3s's forwarded traffic: the roles that install them must add their own forward rules.
- **Other roles add rules through `/etc/nftables.d/`.** The ruleset includes every `*.nft` file there, in the same transaction, so a reload keeps them. A role for a Host Type writes `add rule inet home_forge …` lines to a file of its own, as `docker` does.
- **Only the `inet home_forge` table is managed.** The file never flushes the whole ruleset, so the tables Docker and k3s create survive a reload.
- **Before it changes anything,** it checks that the Workstation's address, as the Host sees it, is in `nftables_ssh_sources`. A wrong list fails the run instead of locking you out.
- **ufw is removed,** so there is one owner of the firewall rules.
- **Each write is checked twice:** `nft -c` validates the file before it is put in place, and after the reload the role checks that the table is loaded with a drop policy on input and that `nftables.service` starts at boot. The second check is skipped in check mode.

| Variable               | Required | Meaning                                                       |
| ---------------------- | -------- | ------------------------------------------------------------- |
| `nftables_ssh_sources` | yes      | The CIDRs that may reach SSH, IPv4 and IPv6 in one list       |

It is set in the gitignored inventory, as `inventory/home-forge.example.yaml` shows. A family with no entries gets no SSH rule, so SSH over that family is dropped.

Never stop or restart `nftables.service`: its `ExecStop` runs `nft flush ruleset`, which also wipes Docker's and k3s's tables. A reload is safe. To see every table, run `sudo nft list ruleset`.

#### Firewalled out

If a Host drops your SSH connection, log in at its console. Run `sudo nft delete table inet home_forge`, which removes only this role's table, and fix the cause in the repository before running the playbook again.

### docker

Installs Docker Engine and the Compose plugin on Docker Hosts, and configures the daemon. It runs in `docker-host.yaml`, after the Baseline. Why Docker, why rootful, and why Docker's repository is in [ADR 0003](../docs/adr/0003-run-docker-hosts-on-rootful-docker-engine.md).

- **Pinned and held.** The packages come from Docker's apt repository at the exact versions in `roles/docker/vars/main.yaml`, and are held in apt. To change them, follow [Upgrade Docker](docs/runbooks/upgrade-docker.md). The committed signing key is checked against Docker's published fingerprint before it is installed.
- **Data on the data disk.** Docker's `data-root` is `/data/docker`, and containerd's `root` is `/data/containerd`: with the containerd image store, images and layers live in containerd's root, which `data-root` does not move. `/data` is a separate disk that Bootstrap mounts. The role stops if it is not a mount point, and systemd drop-ins keep both daemons from starting without it.
- **The daemon:** the `local` log driver, rotated at 10 MB with five files per container; `live-restore`, so a restart or upgrade leaves containers up; `no-new-privileges` by default; and networks only from `172.16.0.0/12`.
- **Published Ports are filtered.** The role appends forward rules to the `home_forge` table through `/etc/nftables.d/docker.nft`: replies, traffic from Docker's bridges, and new connections to Published Ports only from `docker_published_sources`.
- **No one is in the `docker` group.** Membership is root without a password. Use `sudo docker`. The role fails if the group has members.
- **Each write is checked twice:** `dockerd --validate`, `containerd config dump`, and `nft -c` check the files before they are put in place, and afterwards the role checks the running daemon's version and settings, containerd's root, and the forward chain. The second check is skipped in check mode.

| Variable                   | Required | Meaning                                                                            |
| -------------------------- | -------- | ---------------------------------------------------------------------------------- |
| `docker_published_sources` | yes      | The CIDRs that may reach Published Ports, IPv4 and IPv6 in one list; `[]` for none |

It is set for the `docker_hosts` group in the gitignored inventory, as `inventory/home-forge.example.yaml` shows.

## Usage

Run every command from this directory, so that `ansible.cfg` is loaded. Ansible reads `ansible.cfg` from the current directory and does not search parent directories.

### Prepare the inventory

The playbooks run against `inventory/home-forge.yaml`, which holds the real Host names, addresses, and personal values. It is gitignored and never committed, so create it from the example once:

```sh
cp inventory/home-forge.example.yaml inventory/home-forge.yaml
```

Then replace every placeholder in the copy: each Host's `ansible_host` and `ansible_user`, the Admin User's variables, `nftables_ssh_sources`, and `docker_published_sources`. The comments in the file say what each value is. When the example gains a Host, a group, or a variable, add it to your copy too.

The file exists only on the Workstation. Keep a backup of it somewhere private, outside this repository.

### Run a playbook

Preview a change with check mode first, and add `--diff` to see what would change:

```sh
ansible-playbook -i inventory/home-forge.yaml playbooks/site.yaml --check --diff
```

Apply it once the preview looks right:

```sh
ansible-playbook -i inventory/home-forge.yaml playbooks/site.yaml
```

To narrow a run, add `--limit` for a Host or group, `--tags` for roles, or both:

```sh
ansible-playbook -i inventory/home-forge.yaml playbooks/site.yaml --limit srv-prd-dkr-01 --tags sshd
```

## Validation

```sh
ansible-lint
ansible-playbook -i inventory/home-forge.example.yaml --syntax-check playbooks/site.yaml
```
