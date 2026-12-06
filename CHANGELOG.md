# Changelog

## v1.1.0 — 2026-12-05

### Added
- **Extra roles & `game-dev` role:** Added space-separated `EXTRA_ROLES` support in `config.env` and `provision.sh`, plus `roles/game-dev.sh` (Node 22 LTS sha256-verified in `/usr/local`, Chrome/Chromium, `ffmpeg`, ImageMagick, Inkscape, Blender, `xvfb`, Mesa Vulkan, and optional sha512-verified Godot 4 via `DEVVM_GAME_DEV_GODOT=1` / `DEVVM_GAME_DEV_GODOT_VERSION`, default `4.7.2`; live-validated on Ubuntu 24.04, Godot opt-in path untested).
- **SPICE/QXL display, detached viewer & virtiofs share:** Added `VM_GRAPHICS=spice`, `VM_VIDEO=qxl` (with explicit `VM_RES_X` / `VM_RES_Y` resolution), `./vm.sh view --detach`, optional virtiofs host directory sharing (`VM_SHARE_DIR` / `VM_SHARE_TAG`), and Kubuntu `spice-vdagent` + non-blocking `graphical.target` start (`guests/kubuntu/setup.sh`).
- **Libvirt offline tests:** Added `tests/libvirt.sh` (7th suite in `tests/run.sh`) testing default VNC/virtio, SPICE/QXL 2560x1440, and virtiofs `virt-install` argument generation with self-contained shims (`qemu-img`, `xorriso`, `virt-install`) for CI runners.

### Validation Summary
- **Offline:** `bash tests/run.sh` 7/7 suites passing (`syntax`, `guests`, `compose` incl. `extra=game-dev`, `unit`, `libvirt`, `multivm`, `tracker`).
- **Live KVM:** `game-dev` (`ubuntu`, `ROLE=dev EXTRA_ROLES=game-dev`: Node `v22.23.5`, Chrome `158.0.8127.107`, `ffmpeg 6.1.1`, `ImageMagick 6.9.12-98`, `Inkscape 1.2.2`, `Blender 4.0.2`, `xvfb-run`, `vulkaninfo`), `arch-dev` (`ROLE=dev`, kernel `7.3.6-arch1-2`), and `fedora-dev` (`ROLE=dev`, kernel `7.2.11-300.fc45`, SELinux `Enforcing`), all `guest: DONE` and checkpointed.

## v1.0.0 — 2026-12-03

Initial public release of `lin-devvm`.

### Features
- **Eight Linux guests:** `ubuntu`, `kubuntu` (KDE Plasma + SDDM), `debian` (13 genericcloud, SHA-512), `fedora`, `arch`, `opensuse`, `rocky`, and `omarchy` (partial/Arch-base-only; Omarchy `install.sh` aborts on cloud images lacking limine + btrfs).
- **Roles:** `ROLE=dev` (interactive workstation with sudo and toolchains) and `ROLE=ai` (unprivileged `agent` user isolated from `dev`'s home, persistent `/work` data disk preserved across `./vm.sh reset`, Node LTS, Claude Code, `uv`, `devvm-agent-run` resource-limited systemd scope wrapper, and `/etc/devvm/devvm-agent@.service.example`).
- **Loopback-only web IDE (`WEB=1`):** `code-server` bound to guest `127.0.0.1`, reached exclusively over an SSH tunnel via `./vm.sh web` (with a second instance for `agent` in `ROLE=ai`).
- **Day-2 lifecycle & multi-VM coexistence:** `./vm.sh` (`start`, `stop`, `kill`, `status`, `wait`, `view`, `ip`, `ssh [--agent]`, `web`, `push`, `pull`, `checkpoint`, `rollback`, `reset`, `list`, `destroy`) with deterministic slot-derived SSH/web ports and MAC addresses so multiple VMs run side by side without collision.
- **Local build tracker:** zero-dependency Node dashboard (`tools/track.sh serve`) on `127.0.0.1:4790` with SSE updates.

### Hardening & Tests
- **CI workflow:** pinned `actions/checkout` to commit SHA (`v4`) with `persist-credentials: false`, `contents: read` permissions, concurrency cancellation, and job timeout.
- **Input & seed hardening:** validated `GUEST`, `ROLE`, `VM_NAME`, user names, `WEB`, disk/RAM/CPU numbers, and port ranges in `config.env`; enforced `0600` permissions on `seed.iso`; YAML single-quoted `DEVVM_WEB_PASS` in `code-server` config; honored `YES=1` in `./vm.sh destroy`.
- **Checksum & download safety:** atomic `.part` download + SHA-256/SHA-512 verification in `lib/images.sh` (including `SHA512 (name) = hash` and `sha512:` specs) and SHA-256 verification of the Node LTS tarball in `roles/ai.sh`; fixed `gpasswd` in `roles/ai.sh` so only `agent` is stripped from `sudo`; updated tracker `IMAGE_SUMS` detection and HTTP method/SSE guards in `tools/tracker/server.mjs`.
- **Test suites:** 6 offline suites in `tests/run.sh` (`syntax.sh` across all scripts + `node --check`, `guests.sh`, `compose.sh` across all 8 guests × `dev`/`ai` × `web=0/1`, `unit.sh`, `multivm.sh`, `tracker.sh`) plus opt-in live KVM suites (`tests/live-multivm.sh`, `tests/live-agent.sh`).

### Validation Summary
- **Offline:** `tests/run.sh` 6/6 suites passing locally and on `om1` (Omarchy 4.5.0 / Arch host).
- **Live KVM:** 7/8 guests (`ubuntu`, `kubuntu`, `debian`, `fedora`, `arch`, `rocky`, `opensuse`) validated end-to-end on `ROLE=ai WEB=1`; `omarchy` validated through Arch base `DONE`; `ROLE=dev`, `checkpoint`/`rollback`, `reset` preserving `/work`, `tests/live-multivm.sh` (local + `om1`), and `tests/live-agent.sh` (local + `om1`) all passed and cleaned up.
