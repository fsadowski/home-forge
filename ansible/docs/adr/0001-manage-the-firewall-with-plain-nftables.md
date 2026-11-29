---
status: accepted
date: 2026-11-29
---

# 0001. Manage the firewall with plain nftables, in a table of its own

## Context

Every Host needs an inbound firewall: SSH from known networks only, everything else dropped. Hosts run Ubuntu 26.04 LTS, where the kernel firewall is nftables and ufw ships installed but inactive.

Two constraints shape the choice:

- **Exact state.** A rule removed from the repository must disappear from the Host. Otherwise the firewall drifts from the code.
- **Coexistence.** Docker Hosts and Cluster Nodes run Docker and k3s, which install their own NAT and forwarding rules. A firewall that resets the whole ruleset wipes those rules, and container networking breaks the next time the firewall is reloaded.

Until now, every role has used only `ansible.builtin`, so no Ansible collection needs to be pinned and updated.

## Decision

The `nftables` role writes `/etc/nftables.conf` from a template and loads it with `nftables.service`.

- **The file owns one table, `inet home_forge`.** It creates the table, deletes it, and defines it again, in one `nft -f` transaction. It never uses `flush ruleset`, so tables that Docker and k3s create are left alone.
- **One `inet` table covers IPv4 and IPv6,** so both follow the same policy.
- **ufw is removed,** so the role is the only owner of firewall rules.
- **No collection is added.** The template, validation with `nft -c`, and the checks all use `ansible.builtin`. The check that the Workstation stays allowed in uses Python's `ipaddress` module on the Host instead of `ansible.utils`.

## Consequences

- The whole ruleset is in one reviewable file, and a reload is atomic: it applies completely or not at all.
- Rules are written in nft syntax, which is less familiar than ufw's commands.
- Every base chain on a hook must accept a packet for it to pass. The `forward` chain drops by default, so the roles that install Docker and k3s must add their own forward rules.
- `nftables.service` must never be stopped or restarted: its `ExecStop` runs `nft flush ruleset`, which wipes the other tables too. Reloading is safe.
- A packet Docker or k3s allows in their tables can still be dropped in this one, and a rule here cannot override a drop in theirs. Debugging means reading every table, with `nft list ruleset`.

## Considered Options

- **ufw through `community.general.ufw`:** familiar on Ubuntu, but it adds a collection to pin, and it manages rules one by one, so a rule removed from the repository stays on the Host unless extra reset logic is written.
- **firewalld:** another daemon, and its zone model fits RHEL-family systems better than Ubuntu.
- **`flush ruleset` at the top of the file:** the simplest way to get exact state, and Ubuntu's default, but it wipes Docker's and k3s's rules on every reload.
