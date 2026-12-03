# Upgrade Docker

Moves Docker Hosts to new versions of Docker Engine, containerd, and the Compose and Buildx plugins. Terms are defined in [`GLOSSARY-MAP.md`](../../../GLOSSARY-MAP.md). Why the packages are pinned and held is in [ADR 0003](../../../docs/adr/0003-run-docker-hosts-on-rootful-docker-engine.md).

The packages are held in apt, so `apt upgrade` leaves them alone. Upgrade them only this way.

## Steps

1. Read the release notes for every version between the current pins and the new ones: [Docker Engine](https://docs.docker.com/engine/release-notes/), [Compose](https://github.com/docker/compose/releases), [Buildx](https://github.com/docker/buildx/releases), and [containerd](https://github.com/containerd/containerd/releases). Look for breaking changes, removed options in `daemon.json`, and changes to firewall rules.

2. List the versions Docker's repository offers. Run it on a Docker Host, where the repository is configured:

   ```sh
   apt-cache madison docker-ce docker-ce-cli containerd.io docker-compose-plugin docker-buildx-plugin
   ```

3. On a branch, update `docker_packages` in `roles/docker/vars/main.yaml` with the new version strings, copied in full, including the epoch, such as `5:`, and the `~ubuntu.26.04~resolute` suffix. Keep `docker-ce` and `docker-ce-cli` at the same version.

4. Preview the change from `ansible/`:

   ```sh
   ansible-playbook -i inventory/home-forge.yaml playbooks/site.yaml --tags docker --check --diff
   ```

5. Open a pull request with the new pins and the preview, and merge it once it is reviewed.

6. Apply it:

   ```sh
   ansible-playbook -i inventory/home-forge.yaml playbooks/site.yaml --tags docker
   ```

   The daemon restarts with `live-restore` on, so running containers stay up. The role checks afterwards that the daemon runs the pinned version.

7. Check that the services still work: `sudo docker ps` shows every container up, and each service answers.

## If it goes wrong

Revert the pull request and apply again. A downgrade can fail, because the role does not allow apt to downgrade. If it does, on the Host, unhold the packages and install the previous versions by hand, then run the playbook to hold them again:

```sh
sudo apt-mark unhold docker-ce docker-ce-cli containerd.io docker-compose-plugin docker-buildx-plugin
sudo apt-get install --allow-downgrades docker-ce=<version> docker-ce-cli=<version> containerd.io=<version> docker-compose-plugin=<version> docker-buildx-plugin=<version>
```
