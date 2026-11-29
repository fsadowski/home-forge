# Bootstrap a Physical Host

Makes a new Physical Host reachable over SSH as the Service User, so Host Configuration can take over. Terms are defined in [`GLOSSARY-MAP.md`](../../../GLOSSARY-MAP.md). VM Hosts are bootstrapped by Provisioning instead.

## Before you start

- The Host's name, from the [Host naming convention](../../../docs/host-naming.md).
- The Service User's public key, from the Workstation. Its private key is root on every Host, so it stays on the Workstation, protected by a passphrase or a hardware key.
- A keyboard and screen on the Host.

## Steps

1. Install Ubuntu 26.04 LTS Server, with the OpenSSH server selected. Set the hostname to the Host's name.

2. Log in with the account the installer created, and create the Service User. `<service-user>` stands for its real name:

   ```sh
   sudo useradd --create-home --shell /bin/bash <service-user>
   ```

3. Install the Service User's public key:

   ```sh
   sudo install -d -m 0700 -o <service-user> -g <service-user> /home/<service-user>/.ssh
   echo '<public-key>' | sudo tee /home/<service-user>/.ssh/authorized_keys
   sudo chown <service-user>:<service-user> /home/<service-user>/.ssh/authorized_keys
   sudo chmod 0600 /home/<service-user>/.ssh/authorized_keys
   ```

4. Give it passwordless sudo, checking the file before it is used:

   ```sh
   echo '<service-user> ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/<service-user>
   sudo chmod 0440 /etc/sudoers.d/<service-user>
   sudo visudo -cf /etc/sudoers.d/<service-user>
   ```

5. Lock its password, so the key is the only way in:

   ```sh
   sudo passwd -l <service-user>
   ```

6. From the Workstation, check key login and sudo. The command prints `root`, with no password prompt:

   ```sh
   ssh <service-user>@<host-address> sudo -n whoami
   ```

7. Add the Host to the local inventory, `ansible/inventory/home-forge.yaml`, in its Host Type group and its Environment group.

The installer's account can be removed once the `common` playbook has run successfully.
