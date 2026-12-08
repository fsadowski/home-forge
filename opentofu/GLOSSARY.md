# Provisioning

Creates and destroys VM Hosts with OpenTofu. Shared terms, such as VM Host and Hypervisor, are defined in [`GLOSSARY-MAP.md`](../GLOSSARY-MAP.md).

## Language

**VM Template**:
A stopped VM on a Hypervisor that VM Hosts are cloned from. It is never started, and it is not a Host.
_Avoid_: golden image, base image, base VM
