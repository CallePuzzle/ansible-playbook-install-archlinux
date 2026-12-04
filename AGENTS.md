# AGENTS.md - Ansible Playbook for Arch Linux Installation

## Project Overview

This repository contains Ansible playbooks for automating the installation and configuration of Linux on various devices. It supports three main use cases (multi-distro, see issue #37):

1. **CachyOS Configuration** (`cachyos/`): Post-install configuration of the TUXEDO laptop, freshly installed with the official CachyOS installer (Btrfs + Limine + `linux-cachyos`). This is the primary flow for the `tuxedo` host.
2. **Arch Linux Installation & Configuration** (`laptop/`, `archlinux/`): Legacy flow — install Arch from ISO (LUKS2+LVM+GRUB) and configure the user environment. Still used by the `msi` host.
3. **Steam Deck Configuration** (`steam-deck/`): For enabling desktop mode on Steam Deck devices running SteamOS.

Inventory groups select the distro: `cachyos`, `arch`, `steamos`.

### Supported Hosts

| Host | Group | Type | Description |
|------|-------|------|-------------|
| `tuxedo` | `cachyos` | Laptop | TUXEDO InfinityBook 14 Gen10 - AMD (Radeon 860M), CachyOS (Btrfs + Limine) |
| `msi` | `arch` | Laptop | MSI Modern 15 - Intel-based laptop, Arch Linux |
| `desk` | `steamos` | Steam Deck | Steam Deck in desktop mode |

### Technology Stack

- **Automation**: Ansible (Core)
- **CachyOS (tuxedo)**: Btrfs filesystem, Limine bootloader, `linux-cachyos` kernel (+ `linux-cachyos-lts` fallback), repos v4 (x86-64-v4), `paru` AUR helper
- **Arch legacy (msi)**: LUKS2 full disk encryption, LVM2, GRUB
- **Desktop Environment**: KDE Plasma with plasmalogin display manager (CachyOS); SDDM on Arch legacy
- **Shell**: Fish with fisher plugin manager
- **Terminal**: Ghostty
- **Editor**: Zed (primary)

## Project Structure

```
.
├── inventory.ini              # Hosts grouped by distro: cachyos, arch, steamos
├── .vault-password-file       # Ansible vault password (excluded from git)
├── .gitignore                 # Excludes .venv and .vault-password-file
├── .sops.yaml                 # sops+age encryption rules for files/secrets/
│
├── cachyos/                   # CachyOS post-installation configuration (host: tuxedo)
│   ├── 000-base.yaml          # Ensure-mode base: user/sudoers, repos check, kernels, plasmalogin, DNS, timesyncd, timezone
│   ├── 010-configure.yaml     # User environment: packages, KDE settings, fish, SSH
│   ├── 011-podman.yaml        # Podman installation and configuration
│   ├── 020-developer.yaml     # Developer tools: Zed editor configuration
│   ├── 030-aur.yaml           # AUR helper (paru, parametrizable via aur_helper)
│   ├── 040-hardware-tuxedo.yaml  # TUXEDO DKMS drivers + tccd; kernel workarounds off by default
│   ├── 050-asdf.yaml          # asdf-vm, plugins and versions (deploys .tool-versions)
│   └── 060-secrets.yaml       # Deploys sops-encrypted secrets from files/secrets/
│
├── archlinux/                 # LEGACY Arch post-installation playbooks (hosts: arch → msi)
│   ├── 000-base.yaml          # Base system: user creation, Xorg/Plasma, mirror ranking
│   ├── 010-configure.yaml     # User environment: packages, KDE settings, fish, SSH
│   ├── 011-podman.yaml        # Podman installation and configuration
│   ├── 020-developer.yaml     # Developer tools: Zed editor configuration
│   ├── 030-aur.yaml           # AUR helper installation (yay)
│   ├── 040-tuxedo.yaml        # Tuxedo hardware/drivers on Arch+GRUB (refuses to run on CachyOS)
│   └── 050-asdf.yaml          # asdf-vm and language plugins
│
├── laptop/                    # LEGACY fresh installation playbooks (run from Arch ISO)
│   ├── 000-platform-base.yaml # Disk partitioning, LUKS, LVM, base packages
│   ├── 005-mount-the-installation.yaml  # Mount existing installation
│   └── 010-configure-chroot-env.yaml    # Chroot configuration, bootloader
│
├── steam-deck/                # Steam Deck specific playbooks (hosts: steamos → desk)
│   ├── playbook.yaml          # Initial desktop mode setup
│   ├── after-SO-upgrade.yaml  # Reinstall packages after SteamOS updates
│   └── tasks/
│       └── packages.yaml      # Shared package management tasks (both playbooks)
│
├── host_vars/                 # Host-specific variables (encrypted with vault)
│   ├── msi.yaml              # MSI laptop: disk config, LUKS passwords, user hashes
│   └── tuxedo.yaml           # Tuxedo/CachyOS: user hash, aur_helper, tuxedo_workarounds
│
└── files/                     # Static files to deploy
    ├── git.config            # Git configuration template
    ├── id_ed25519            # SSH Ed25519 private key (sensitive, vault-encrypted)
    ├── id_ed25519.pub        # SSH Ed25519 public key
    └── secrets/              # Secrets encrypted with sops+age (GPG key, npmrc, context7, OCI keys)
```

## Setup and Dependencies

### Initial Setup

```bash
# Create Python virtual environment
python3 -m venv .venv
source .venv/bin/activate

# Install Ansible
pip install ansible

# Install required Ansible collections
ansible-galaxy collection install community.crypto community.general kewlfft.aur community.sops
```

**Important**: Always activate the virtual environment before running playbooks:
```bash
source .venv/bin/activate
```

## Running Playbooks

### CachyOS Configuration (tuxedo)

Fresh install is done with the official CachyOS installer (Btrfs + Limine + `linux-cachyos`); enable `sshd` on the target so Ansible can connect. Then run, in order:

```bash
# Base: ensure user/sudoers, repos check, kernel headers + LTS fallback, plasmalogin, DNS, timesyncd, timezone
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/000-base.yaml -K

# User environment, podman, developer, AUR helper (paru), hardware, asdf
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/010-configure.yaml -K
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/011-podman.yaml -K
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/020-developer.yaml -K
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/030-aur.yaml -K
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/040-hardware-tuxedo.yaml -K
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file cachyos/050-asdf.yaml -K

# Secretos (sops+age: GPG, npmrc, context7, claves OCI); sin -K — no hay tareas con sudo.
# Usa la clave age de ~/projects/age-key.txt (requiere binario `sops` en el controlador)
ansible-playbook -i inventory.ini cachyos/060-secrets.yaml
```

Notes:

* `-K` asks for the sudo password of the remote user (the installer already creates it).
* `040-hardware-tuxedo.yaml` applies hardware workarounds only with `tuxedo_workarounds: true` (disabled by default; see issue #37 Fase 4 checklist).
* Re-rank mirrors on demand: add `--tags mirrors` to `000-base.yaml`.
* The private SSH key in `files/id_ed25519` is vault-encrypted; the `file` lookup decrypts it automatically thanks to `--vault-password-file` (always pass it, even for playbooks that do not seem to need secrets).

### Laptop Fresh Installation (legacy, msi)

This is a two-phase process run from the Arch Linux Live ISO:

```bash
# Phase 1: Partition, encrypt, and install base system
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file laptop/000-platform-base.yaml -k

# Phase 2: Configure chroot environment and bootloader
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file laptop/010-configure-chroot-env.yaml -k
```

After installation, exit chroot and reboot:
```bash
root@archiso# exit
root@archiso# reboot
```

### Post-Installation Configuration (legacy, msi)

After the base system is installed and rebooted (only for the `arch` group):

```bash
# First run (as root, requires SSH root login temporarily enabled)
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file archlinux/000-base.yaml -k

# Subsequent runs (as user with sudo)
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file archlinux/010-configure.yaml -kK
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file archlinux/020-developer.yaml -kK
```

### Steam Deck Configuration

```bash
# Initial desktop mode setup
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file steam-deck/playbook.yaml -kK

# After SteamOS upgrades (reinstalls packages)
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file steam-deck/after-SO-upgrade.yaml -kK
```

## Host Variables Structure

Host variables in `host_vars/` define device-specific configuration.

**tuxedo (CachyOS)** — the CachyOS installer handles disk layout (Btrfs + Limine), so there are no disk vars anymore:

```yaml
user_name: cesar

# AUR helper (CachyOS ships paru)
aur_helper: paru

# Hardware workarounds (disabled by default, see cachyos/040-hardware-tuxedo.yaml)
tuxedo_workarounds: false

# Encrypted password hash (ansible-vault encrypted)
user_password_hash: !vault |
  $ANSIBLE_VAULT;1.1;AES256
  ...
```

**msi (Arch legacy)** — disk vars used by the `laptop/` installation playbooks:

```yaml
# Disk configuration
disk_name: "/dev/nvme0n1"
boot_partition: "/dev/nvme0n1p1"
boot_partition_size: "512MiB"

# LUKS encryption settings
luks_device:
  device: "/dev/nvme0n1p2"
  name: "cryptlvm"
  type: "luks2"
  uuid: "..."  # Optional, for boot cmdline

# Encrypted passphrase (ansible-vault encrypted)
luks_device_passphrase: !vault |
  $ANSIBLE_VAULT;1.1;AES256
  ...

# LVM partitions
lvm_partitions:
  - name: swap
    size: 16g        # Or 8g depending on host
    type: swap
  - name: root
    size: "100%FREE"
    type: ext4
    path: /

# Hardware settings
cpu_vendor: intel    # or amd

# User settings
user_name: cesar

# Encrypted password hashes (ansible-vault encrypted)
root_password_hash: !vault | ...
user_password_hash: !vault | ...
```

## Security Considerations

### Vault Usage

Sensitive data is encrypted with Ansible Vault:
- LUKS passphrases
- Root and user password hashes
- SSH private keys (in `files/`)

**Managing vault secrets:**

```bash
# Encrypt a string for use in variables
ansible-vault encrypt_string 'your_value' --name 'variable_name'

# Edit encrypted file
ansible-vault edit host_vars/msi.yaml

# View encrypted file
ansible-vault view host_vars/msi.yaml
```

### Secrets with sops + age

`files/secrets/` holds secrets encrypted with sops+age (rules in `.sops.yaml`), deployed by
`cachyos/060-secrets.yaml`. The age private key is NEVER in the repo: it lives in
`~/projects/age-key.txt` (keep a copy in a password manager or an encrypted backup).
Requires the `sops` binary on the controller (`sudo pacman -S sops`, or `~/.local/bin/sops`).

```bash
# Encrypt a new secret (the .sops.yaml rules select the age key)
sops --encrypt --in-place files/secrets/<file>

# Decrypt / inspect
sops --decrypt files/secrets/<file>
```

Current contents: GPG private key (`gpg-private.gpg`), GPG revocation certificate
(`gpg-revocation.cert`, deployed to `~/.gnupg/openpgp-revocs.d/`), npmrc with the GitHub
Packages token, context7 API key, OCI API keys (`jilguedev`, `tf`).

### Password Hash Generation

Generate SHA-512 password hashes for vault storage:

```bash
# Using openssl (recommended)
openssl passwd -6

# Or using mkpasswd
mkpasswd --method=SHA-512
```

**Important**: Store hashes without trailing newlines. Use the `trim` filter in playbooks:
```yaml
password: "{{ user_password_hash | trim }}"
```

### SSH Keys

The `files/` directory contains SSH private keys that are deployed to hosts:
- `id_rsa` and `id_ed25519`: Private keys (mode 0600)
- `id_rsa.pub` and `id_ed25519.pub`: Public keys

These are git-tracked but marked as sensitive. Ensure proper permissions.

## Code Style Guidelines

### YAML Conventions

- **File naming**: Use 3-digit prefix for ordering (e.g., `000-base.yaml`)
- **Document start**: Always use `---` at the beginning
- **Indentation**: 2 spaces (Ansible requirement)
- **Key ordering**: name, hosts, vars, tasks

### Playbook Structure

```yaml
---
- name: Descriptive play name
  hosts: all
  vars:
    variable_name: value
  become: yes
  become_method: sudo
  tags:
    - tagname
  tasks:
    - name: Task description
      module_name:
        option1: value
        option2: value
```

### Module Usage

- **Prefer native modules** over `command`/`shell` when possible
- **FQCN (Fully Qualified Collection Names)** for clarity:
  - `community.crypto.luks_device`
  - `community.general.timezone`
  - `ansible.builtin.copy`
- **Use `remote_src: yes`** for operations on remote files

### Idempotency

- Use modules that support idempotency (`pacman`, `service`, `copy`, etc.)
- Avoid `command`/`shell` unless necessary
- For non-idempotent commands, use `changed_when` and `failed_when`

Example:
```yaml
- name: Rank mirrorlist
  shell: "rankmirrors -n 6 /etc/pacman.d/mirrorlist.backup > /etc/pacman.d/mirrorlist"
  when: not mirrorlist_backup.stat.exists
  changed_when: true
```

### Tags

Use tags for selective execution:
- `installation`: Initial installation tasks
- `packages`: Package installation
- `configuration`: System configuration
- `ssh`: SSH key deployment

## Testing and Validation

### Syntax Checking

```bash
# Check playbook syntax
ansible-playbook --syntax-check archlinux/000-base.yaml

# List all tasks without executing
ansible-playbook -i inventory.ini --list-tasks archlinux/000-base.yaml
```

### Dry Run (Check Mode)

```bash
# Check mode - shows what would change without applying
ansible-playbook -i inventory.ini --vault-password-file .vault-password-file --check archlinux/010-configure.yaml -kK
```

### Linting

```bash
# Install ansible-lint
pip install ansible-lint

# Lint specific playbook
ansible-lint archlinux/000-base.yaml

# Lint all playbooks
ansible-lint
```

## Testing with Molecule

The project uses **Molecule** with **Podman** for automated testing of Ansible playbooks in isolated Arch Linux containers.

### Why Molecule + Podman?

- **Rootless containers**: No daemon required, more secure
- **systemd support**: Can test service management (SDDM, NetworkManager, etc.)
- **Idempotency testing**: Automatically verifies playbooks can run multiple times without changes
- **Fast feedback**: Test changes locally before deploying to real hardware

### Setup

```bash
# Ensure virtual environment is activated
source .venv/bin/activate

# Install testing dependencies (already included in requirements)
pip install molecule molecule-podman ansible-compat

# Ensure podman is installed on your system
sudo pacman -S podman
```

### Test Structure

```
molecule/
└── default/
    ├── molecule.yml      # Main configuration (platforms, provisioner, verifier)
    ├── Dockerfile        # Arch Linux image with systemd
    ├── create.yml        # Create test container
    ├── destroy.yml       # Destroy test container
    ├── prepare.yml       # Prepare container (users, sudo, packages)
    ├── converge.yml      # Execute playbooks under test
    └── verify.yml        # Verify expected state after execution
```

### Running Tests

```bash
# Run full test sequence (destroy → create → prepare → converge → idempotence → verify → destroy)
molecule test

# Run specific steps during development
molecule create      # Create and start the container
molecule prepare     # Run prepare playbook
molecule converge    # Run playbooks under test
molecule idempotence # Verify idempotency (run converge again, expect no changes)
molecule verify      # Run verification tests
molecule destroy     # Clean up container

# Login to container for debugging
molecule login

# Run with verbose output
molecule --debug test
```

### Test Configuration

The default scenario tests:
1. **000-base.yaml**: User creation, Xorg/Plasma installation, timezone, services
2. **010-configure.yaml**: Packages, KDE settings, fish shell, SSH keys

To test individual playbooks, edit `molecule/default/converge.yml` and comment/uncomment the appropriate `include_tasks` sections.

### Adding New Tests

To add verifications to `verify.yml`:

```yaml
- name: Verify specific condition
  ansible.builtin.assert:
    that:
      - some_condition_is_met
    fail_msg: "Descriptive error message"
    success_msg: "Success message"
```

### CI/CD Integration

For GitHub Actions or similar CI:

```yaml
- name: Run Molecule tests
  run: |
    source .venv/bin/activate
    molecule test
```

### Known Limitations

- **AUR packages**: Building AUR packages in containers requires `base-devel` and can be slow
- **GUI applications**: Services like SDDM can be enabled but won't start properly without a display
- **Hardware-specific tasks**: Tasks depending on specific hardware (Bluetooth, graphics) may need mocking

## Troubleshooting

### Common Issues

1. **SSH connection failures**: Ensure target host has SSH running and credentials are correct
2. **Vault password errors**: Verify `.vault-password-file` contains correct password
3. **Collection not found**: Run `ansible-galaxy collection install` for required collections
4. **Permission denied**: Use `-k` for SSH password or `-kK` for both SSH and sudo passwords

### Inventory Connection Details

From `inventory.ini`:
- `tuxedo` (`cachyos` group): local connection (ansible_connection=local; the controller runs on this machine), user: cesar
- `msi` (`arch` group): localhost via SSH (used during chroot/installation), user: cesar
- `desk` (`steamos` group): 192.168.1.173, user: deck

All hosts use `StrictHostKeyChecking=no` for easier automation.

## Workflow Summary

1. **New CachyOS laptop setup (tuxedo)**:
   - Boot CachyOS ISO → official installer (Btrfs + Limine + `linux-cachyos`) → enable `sshd`
   - Run in order: `cachyos/000-base.yaml` → `010-configure` → `011-podman` → `020-developer` → `030-aur` → `040-hardware-tuxedo` → `050-asdf` → `060-secrets`
   - Validate hardware per issue #37 Fase 4 (suspend keyboard, Radeon 860M, tccd, NIC 2.5G)

2. **New Arch laptop setup (legacy, msi)**:
   - Boot Arch ISO → Start SSH → Run `laptop/000-platform-base.yaml` → Run `laptop/010-configure-chroot-env.yaml` → Reboot
   - Run `archlinux/000-base.yaml` → Run `archlinux/010-configure.yaml` → Run `archlinux/020-developer.yaml`

3. **Steam Deck setup**:
   - Switch to desktop mode → Run `steam-deck/playbook.yaml`
   - Optionally run `cachyos/020-developer.yaml` (or `archlinux/`) for Zed configuration

4. **After SteamOS update**:
   - Run `steam-deck/after-SO-upgrade.yaml` to restore packages
