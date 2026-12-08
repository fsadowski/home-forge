---
status: accepted
date: 2026-12-08
---

# 0005. Run VM Hosts on Proxmox, configured by hand

## Context

VM Hosts need a Hypervisor, and Provisioning needs an API on it to create them. The homelab has two Hypervisors, which are standalone and not a Proxmox cluster.

The engineering standards in [`AGENTS.md`](../../AGENTS.md) rule out changes made by hand. The Hypervisor's configuration was an exception until a decision covered it. This ADR is that decision.

Proxmox was installed before this ADR was written. No formal comparison with other hypervisors was made.

## Decision

Hypervisors run Proxmox VE. The reasons:

- **Free and open source.**
- **Common in homelabs,** so guides and answers are easy to find.
- **An API that OpenTofu can use,** through the `bpg/proxmox` provider.

OpenTofu manages the VMs on a Hypervisor, and nothing else on it. The rest is configured by hand: the installation, network, storage, users, permissions, and VM Templates. Every step that has to be repeated gets a runbook, in [`opentofu/docs/runbooks/`](../../opentofu/docs/runbooks/).

Managing the rest from code was turned down for two reasons:

- **Credentials.** OpenTofu would need close to root access to the Hypervisor. Now it has an API token that can manage VMs, use one storage, and use one bridge.
- **Risk.** A mistake in the network configuration could cut off the connection OpenTofu needs to repair it.

## Consequences

- Drift on a Hypervisor is not detected. Nothing compares it with the runbooks, and a setting without a runbook is recorded nowhere.
- Rebuilding a Hypervisor is manual work, and only as complete as the runbooks.
- The token can change or delete every VM on its Hypervisor, including VMs that OpenTofu did not create.
- Provisioning depends on a community provider that is still at version 0.x, so an upgrade can contain breaking changes. Its version is pinned exactly.
- Each Hypervisor needs its own API user, token, and VM Template, because the two are standalone.
