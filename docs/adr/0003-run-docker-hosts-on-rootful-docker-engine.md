---
status: accepted
date: 2026-12-01
---

# 0003. Run Docker Hosts on rootful Docker Engine, from Docker's repository

## Context

A Docker Host runs services as containers, defined as Compose projects in `docker/`. Host Configuration has to install and configure a container runtime on it. Several constraints shape the choice:

- **Exact pins.** Every package this repository installs is pinned to an exact version.
- **Least privilege.** Containers should not run as root where it can be avoided.
- **The firewall.** Every Host runs the `home_forge` nftables table from [Host Configuration ADR 0001](../../ansible/docs/adr/0001-manage-the-firewall-with-plain-nftables.md). Its forward chain drops by default, and a drop there is final, whatever another table accepts.
- **A possible move to Podman.** Podman may replace Docker one day, so the decision should not make that harder than it has to be, without building for it today.

Docker came first because the owner knows it, Compose is the most widely used format for self-hosted services, and most third-party documentation assumes Docker. Podman would be worth revisiting for being rootless by default, having no root daemon, its systemd integration through Quadlet, and the RHEL and OCI ecosystem as a learning goal.

## Decision

Docker Hosts run Docker Engine with the Compose plugin, installed and configured by the `docker` role.

- **Docker Engine now, not Podman.** Nothing is built for Podman beyond what costs nothing, such as plain Compose files. A move to Podman would be recorded in a new ADR that supersedes this one. The Docker Host is tied to Docker: running its services with another runtime makes it a different Host Type, and so a new Host, built and migrated to side by side, as the [Host naming convention](../host-naming.md) requires.
- **From Docker's apt repository, pinned exactly.** Docker's repository keeps older versions installable, so an exact pin keeps working. Ubuntu's archive keeps only the latest version in each pocket, so a pin there breaks with the next update. Docker's signing key is committed to the role, and its fingerprint is checked before it is installed. The pinned packages are held in apt.
- **A rootful daemon.** Least privilege comes from running containers as non-root users where the image allows it, and from `no-new-privileges` as the daemon's default.
- **The `iptables` firewall backend, set explicitly.** On Ubuntu 26.04 this is iptables-nft. Setting it in `daemon.json` keeps a future change of Docker's default from switching it silently.
- **Forward rules in the `home_forge` table.** The `docker` role appends rules to the table's forward chain through the `nftables` role's include directory, `/etc/nftables.d/`. They accept replies, all traffic from Docker's bridges, and new connections to published ports only from `docker_published_sources`.
- **The firewall decides who reaches a published port.** Compose decides which ports are published. A rootful published port is translated with DNAT and goes through the forward chain, not the input chain, so the SSH source list does not protect it. The allowlist in the forward chain does.
- **The `docker` group has no members.** Membership is root without a password, which would bypass the Admin User's password for sudo. Everyone uses `sudo docker`.

## Consequences

- Docker's install guide warns that "firewall rules created with nft are not supported on a system with Docker installed." This setup runs anyway: `home_forge` owns only its own table and never flushes the ruleset, so Docker's tables survive every reload. Debugging means reading both, with `sudo nft list ruleset`.
- A packet to a container must pass Docker's rules and `home_forge`'s. A port published in Compose is unreachable from any network outside `docker_published_sources`, even when Compose binds it to every address.
- Upgrades are deliberate: a pull request bumps the pins, following the [upgrade runbook](../../ansible/docs/runbooks/upgrade-docker.md). The version strings contain the Ubuntu codename, so a new Ubuntu release means new pins.
- The repository now depends on a third-party apt repository and its signing key.
- With `live-restore`, restarting or upgrading the daemon leaves running containers up.
- Docker's networks come from `172.16.0.0/12` only, so they never overlap the LAN.
- Containers' outbound traffic is not filtered, the same as the Hosts'. A compromised container can reach the internet and anything on the LAN that the target itself does not refuse.
- Docker and containerd keep their data on a separate disk mounted at `/data` during Bootstrap, and neither starts without it. `data-root` alone is not enough: with the containerd image store, Docker's default since 29.0, images and container layers live in containerd's root, so the `docker` role also owns `/etc/containerd/config.toml`.
- Rootless is the main thing Podman would bring. Keeping Docker rootful means a future move to Podman remains a meaningful decision, not a repeat of this one.

## Considered Options

- **Podman now:** rootless by default, but less familiar, and further from the Compose examples most services ship with.
- **Rootless Docker:** least privilege without a second runtime, and no interaction with the host firewall at all. Rejected for its caveats: the `pasta` network driver is experimental, keeping clients' source addresses takes extra setup, ports below 1024 need a capability or sysctl, cgroup delegation is partial by default, AppArmor does not apply to containers, and a dedicated account has to run the daemon.
- **Ubuntu's `docker.io` package:** simpler, with no third-party repository, but it cannot be pinned exactly.
- **Docker's nftables firewall backend:** a closer fit for the `home_forge` table, but experimental in Docker 29.10, and without the `DOCKER-USER` chain. Revisit it once it is stable.
- **Exposure controlled by Compose alone:** simpler, but one careless `ports:` entry would expose a service to every network that can reach the Host.
