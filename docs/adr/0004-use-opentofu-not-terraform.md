---
status: accepted
date: 2026-12-08
---

# 0004. Use OpenTofu, not Terraform

## Context

Provisioning creates VM Hosts from code in this repository. Terraform is the best-known tool for this. In 2023 its license changed from the open-source MPL 2.0 to the Business Source License (BSL), and OpenTofu was forked from the last MPL version. The two still share a language and most of their workflow, so the choice is between two similar tools.

The state is a local file on the Workstation. It holds the homelab's addresses and can hold secrets, so it has to be protected at rest.

`AGENTS.md` required OpenTofu before this ADR was written. The ADR was added with the first code that uses it.

## Decision

Provisioning uses OpenTofu, run from the Workstation and pinned in [`mise.toml`](../../mise.toml).

The reasons:

- **Open source.** OpenTofu is licensed under MPL 2.0 and governed by the Linux Foundation.
- **Built-in state encryption.** OpenTofu [encrypts state and saved plans](https://opentofu.org/docs/language/state/encryption/) itself, whatever the backend. The code in `opentofu/` uses this, and refuses to write either one unencrypted.
- **Skills carry over.** The language, the providers, and the plan and apply workflow are largely the same as Terraform's, which is more widely used.

## Consequences

- The configuration does not run on Terraform, because Terraform does not support the `encryption` block. Moving to Terraform would mean decrypting the state first and protecting it some other way.
- Losing the passphrase means losing the state. The VMs keep running, but each one would have to be imported again.
- OpenTofu and Terraform add features separately, so Terraform documentation and examples do not always apply.
- Providers come from the OpenTofu Registry. A provider's own documentation often mentions only Terraform.

## Considered Options

- **Terraform:** the more widely used tool, but under the BSL, and without built-in state encryption. A local state file would be plain text.
