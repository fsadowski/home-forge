---
status: accepted
date: 2026-12-01
---

# 0002. Configure Hosts with Ansible

## Context

Every Host needs its operating system configured the same way each time, from this repository, with no changes made by hand. Configuration must be declarative and idempotent: a second run with no changes must report no changes.

Hosts are created in two ways. A Physical Host is bootstrapped by hand, following the [runbook](../runbooks/bootstrap-physical-host.md). A VM Host is created and bootstrapped by Provisioning. Either way, Bootstrap leaves the Host reachable over SSH as the Service User, and nothing more.

Ansible was chosen as the widely used industry default, a tool worth learning for its own sake. No formal comparison with other tools was made. This ADR is recorded after the roles it governs were merged.

## Decision

Host Configuration uses Ansible, run from the Workstation.

- **It configures existing Hosts only.** Creating Hosts belongs to Provisioning. Ansible takes over once Bootstrap has made a Host reachable.
- **Push, over SSH.** The Workstation runs the playbooks and connects as the Service User. Hosts run no agent and pull nothing.
- **ansible-core, without the community bundle.** The Workstation installs `ansible-core`, pinned in [`mise.toml`](../../../mise.toml), not the `ansible` package and its bundled collections. A collection is added only when a role needs it, and is pinned to an exact version in the same change.

The reasons:

- **Agentless.** A Host needs only SSH and the Service User, so Bootstrap stays small and the same for Physical Hosts and VM Hosts.
- **Learning value.** Ansible is widely used, and experience with it carries over to other work.
- **Readable.** Playbooks and roles are YAML that can be reviewed without knowing a general-purpose programming language.

## Consequences

- Drift is corrected only when a playbook runs. A change made by hand on a Host stays there until the next run, and nothing on the Host reports it.
- Hosts need Python. Ubuntu 26.04 ships it, so Bootstrap does not install it.
- A run over SSH is slower than an agent-based tool, which does not matter for a handful of Hosts.
- Every collection is a deliberate dependency, and roles prefer `ansible.builtin`. Some tasks need more code than a collection module would, as in the [nftables role](0001-manage-the-firewall-with-plain-nftables.md).
- The shared glossary defines a Host as a machine configured by Ansible. Replacing Ansible means superseding this ADR and updating [`GLOSSARY-MAP.md`](../../../GLOSSARY-MAP.md) in the same change.
