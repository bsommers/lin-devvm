# Changelog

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
