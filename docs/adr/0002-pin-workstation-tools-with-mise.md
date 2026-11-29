---
status: accepted
date: 2026-11-29
---

# 0002. Pin Workstation tools with mise

## Context

Every context is operated from the Workstation with command-line tools: ansible-core and ansible-lint today, and OpenTofu, kubectl, and Helm as their contexts are added. The engineering standards require pinned versions, but until now nothing in the repository recorded which tool versions to use. Each Workstation installed whatever it had, often the latest release. A linter or runtime upgrade could then change the result of a check without any change to the code.

The Python tools add a second problem. ansible-lint depends on ansible-core, so when the two are installed separately, the linter can check against a different ansible-core than the one that runs the playbooks.

## Decision

The Workstation's tools are pinned in a committed [`mise.toml`](../../mise.toml) at the repository root, and installed with `mise install`.

- **Exact versions only.** A version prefix such as `2.22` resolves to the newest match, so two Workstations could run different versions.
- **A tool is added in the pull request that first uses it.** The file lists what the repository uses, not what it plans to use.
- **The Python tools share one environment.** ansible-lint is installed with ansible-core [exposed](https://mise.jdx.dev/dev-tools/backends/pypi.html) from the same virtual environment, so both commands use one ansible-core version. Python and uv, which build that environment, are pinned too.
- **`min_version` is set** to the oldest mise release the file was tested with, so an older mise fails with an error instead of misreading the file.

## Consequences

- One `mise install` sets up a Workstation, and a version bump is a reviewable diff.
- mise is a new prerequisite. It is installed by hand, as the [README](../../README.md#prerequisites) describes.
- Docker is not managed by mise. Its daemon is part of the operating system, so it stays a system package.
- A global mise configuration still applies outside the repository. Inside it, the versions in `mise.toml` take precedence.
- The pins cover the tools, not their checksums. A `mise.lock` lockfile would add checksums, but it is not needed yet.
- A dev container can be added later, and install the same tools from `mise.toml`.

## Considered Options

- **asdf:** mise's predecessor, with the same idea. It needs a separate plugin for each tool, and each plugin is third-party code that runs on the Workstation.
- **Nix:** fully reproducible environments, but a much larger learning and maintenance cost than a single-owner repository needs now.
- **A version list in the README:** nothing installs or enforces it, so it drifts.
