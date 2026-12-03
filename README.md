# Ansible Playbook install Arch Linux

Multi-distro automation (issue #37): configure **CachyOS** (`tuxedo`), **Arch Linux** (`msi`) and **SteamOS** (`desk`, Steam Deck in desktop mode).

Hosts are grouped by distro in `inventory.ini` (`cachyos`, `arch`, `steamos`), so each playbook only touches its group.

## CachyOS (tuxedo)

Fresh install is done with the official CachyOS installer (Btrfs + Limine + `linux-cachyos`). Afterwards, apply the playbooks in this order:

```bash
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/000-base.yaml -K
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/010-configure.yaml -K
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/011-podman.yaml -K
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/020-developer.yaml -K
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/030-aur.yaml -K
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/040-hardware-tuxedo.yaml -K
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/050-asdf.yaml -K
```

Notes:

* `000-base.yaml` runs in "ensure" mode (the installer already creates the user and Plasma with plasmalogin — SDDM is gone in Plasma 6.8) and installs `linux-cachyos-headers` + `linux-cachyos-lts` (boot fallback).
* `040-hardware-tuxedo.yaml` installs the TUXEDO DKMS drivers and Control Center. Kernel workarounds are **disabled by default** (`tuxedo_workarounds: false` in `host_vars/tuxedo.yaml`); enable them only if the i8042 keyboard / Radeon 860M flickering bugs reappear.
* To re-rank mirrors on demand: `--tags mirrors` on `000-base.yaml` (runs `cachyos-rate-mirrors`).

## Python Virtual Environment

Create a Python virtual environment and install the dependencies.

```bash
$ python3 -m venv .venv
$ source .venv/bin/activate
$ pip install ansible
```

## Install Collections

Some modules require external collections. Install them with:

```bash
$ ansible-galaxy collection install community.crypto community.general kewlfft.aur
```

## Testing with Molecule

This project uses Molecule with Podman for automated testing of Ansible playbooks in isolated Arch Linux containers.

### Prerequisites

Install Podman on your system:

```bash
$ sudo pacman -S podman
```

Install testing dependencies:

```bash
$ source .venv/bin/activate
$ pip install molecule molecule-podman ansible-compat
```

### Running Tests

Run the full test suite:

```bash
$ molecule test
```

This will:
1. Create an Arch Linux container with systemd
2. Prepare the environment (users, sudo, packages)
3. Execute the playbooks under test
4. Verify idempotency (playbooks can run multiple times without changes)
5. Run verification tests
6. Clean up the container

### Development Workflow

During development, you can run individual steps:

```bash
# Create and start the container
$ molecule create

# Run the prepare playbook (set up users, sudo, etc.)
$ molecule prepare

# Execute playbooks under test
$ molecule converge

# Verify idempotency
$ molecule idempotence

# Run verification tests
$ molecule verify

# Login to the container for debugging
$ molecule login

# Clean up when done
$ molecule destroy
```

### Test Structure

Tests are located in `molecule/default/`:
- `molecule.yml` - Configuration (platform, provisioner, verifier)
- `Dockerfile` - Arch Linux image with systemd
- `converge.yml` - Playbooks to test
- `verify.yml` - Verification tests

## Laptop (legacy)

Download the latest Arch Linux ISO and write it to a USB stick.

``` bash
dd bs=4M if=path/to/archlinux-version-x86_64.iso of=/dev/sdx conv=fsync oflag=direct status=progress
```

Connect to the Internet: https://wiki.archlinux.org/title/Iwd#iwctl

``` bash
root@archiso# iwctl
[iwd]# station wlan0 connect CMCMT
```

When the Arch Linux Live is ready, start the ssh server and set the root password.

``` bash
root@archiso# systemctl start sshd
root@archiso# passwd
```

### Base installation

Run the playbooks to install the minimal Arch Linux system needed to start the laptop.

```bash
$ ansible-playbook -i laptop/inventory.ini --vault-password-file .vault-password-file laptop/000-platform-base.yaml -k
$ ansible-playbook -i laptop/inventory.ini --vault-password-file .vault-password-file laptop/010-configure-chroot-env.yaml -k
```

Exit the chroot environment and reboot the laptop.

```bash
root@archiso# arch-chroot /mnt
root@archiso# passwd
root@archiso# exit
root@archiso# reboot
```

## Arch Linux (msi)

Legacy flow: install Arch Linux from the ISO (`laptop/`) and configure with `archlinux/`. Only the `msi` host still uses it.

After installing Arch Linux, run the playbooks to configure the laptop.

Connect to the Internet: https://wiki.archlinux.org/title/Iwd#iwctl

``` bash
root@host# systemctl start iwd
root@host# iwctl
[iwd]# station wlan0 connect CMCMT
[iwd]# exit
root@host# dhcpclient wlan0
```

The first one needs access by root.
* Allow ssh root login `# vim /etc/ssh/sshd_config`
* Start sshd

```bash
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file archlinux/000-base.yaml -k
```

Now, we can remove the access given in the previous step. And run the rest of the playbooks.

```bash
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file archlinux/010-configure.yaml -kK
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file archlinux/020-developer.yaml -kK
```

## Steam Deck

SteamOS comes pre-installed and pre-configured by default. To use the Steam Deck as a desktop, we need activate it and apply the desktop configuration.

```bash
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file steam-deck/playbook.yaml -kK
```

After SteamOS upgrades, restore the packages installed on top of the read-only system.

```bash
$ ansible-playbook -i inventory.ini --vault-password-file .vault-password-file steam-deck/after-SO-upgrade.yaml -kK
```
