# Host Configuration

Configures the operating system of existing Hosts with Ansible. Shared terms, such as Host and Host Type, are defined in [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md).

## Language

**Baseline**:
The configuration every Host gets, whatever its Host Type: a supported operating system, packages, SSH hardening, the Admin User, and the inbound firewall. Configuration that depends on the Host Type is not part of it, even when it touches the same concern.
_Avoid_: common, base
