---
status: COMPLETE
next: none
---
# Checkpoint (2026-12-16)
**Status:** COMPLETE

Repo https://github.com/bsommers/lin-devvm (public, main, `v1.2.0`).
Live boot-tested ROLE=ai WEB=1: ubuntu, kubuntu(KDE ok), debian, fedora, arch, rocky, opensuse -> DONE, isolation ok, web IDE loopback-only. omarchy: Arch base OK, Omarchy install.sh blocked by its guard (limine+btrfs).
Fixes prior round: q35 machine forced (rocky), secure-boot off for arch/omarchy, SELinux bin_t relabel of code-server node (fedora/rocky), EPEL best-effort htop/ripgrep (rocky), sha512 sums (debian).
Validated 2026-11-25: ROLE=dev (ubuntu) live, checkpoint/rollback, reset confirmation (YES=1 skips). Desktop console password verified live on kubuntu (passwd -S = P; sddm greeter up after first reboot).
Completed 2026-12-02:
- Housekeeping: destroyed all 9 stopped `lin-*` test VMs (~20 GB reclaimed; 177G -> 197G free on /; zero `lin-*` domains/dirs remain).
- Pushed `c5a6ac6` and `1919c36` to `origin/main`.
- Forwarded `OMARCHY_REF`, `OMARCHY_REPO`, `OMARCHY_USER_NAME`, `OMARCHY_USER_EMAIL` in `provision.sh` and verified in `tests/compose.sh`.
- Added offline `tests/multivm.sh` (in `tests/run.sh`, 11 configurations checked) and opt-in live `tests/live-multivm.sh`; ran `IMAGE_OFFLINE=1 bash tests/live-multivm.sh` -> PASS (`lin-multi-a` ubuntu/dev + `lin-multi-b` debian/ai, then cleaned up).
- Cross-host validation on `om1` (Omarchy 4.5.0 / Arch-based host): `tests/run.sh` PASS + cold-start `tests/live-multivm.sh` PASS, cleaned up (`lin-*` domains/dirs empty; Ubuntu + Debian images cached in `~/.cache/lin-devvm/images`).
Completed 2026-12-03:
- Omarchy guest scope decision closed: stays documented as partial / Arch-base-only (no ISO/btrfs provisioning path planned).
- Added opt-in `tests/live-agent.sh` and ran `IMAGE_OFFLINE=1 bash tests/live-agent.sh` -> PASS locally and on `om1` (`lin-agent-test` ubuntu/ai: `devvm-agent-run` `systemd-run --user --scope` + fallback, and `/etc/devvm/devvm-agent@.service.example` active + hardening + clean disable, then destroyed).
- Hardened CI & codebase: pinned `.github/workflows/ci.yml` (`actions/checkout` SHA, `persist-credentials: false`, concurrency, timeout); validated inputs/ports/resources in `config.env`; atomic `.part` download + `sha512:`/BSD `SHA512` support in `lib/images.sh`; `chmod 600` on `seed.iso` in `lib/cloudinit.sh`; Node LTS SHA-256 verification and `gpasswd` fix in `roles/ai.sh`; YAML single-quoted `DEVVM_WEB_PASS` in `roles/web.sh`; `YES=1` support for `vm.sh destroy`; tracker `IMAGE_SUMS` verification, SSE overlap/write guards, and `405` on non-GET/HEAD in `tools/tracker/server.mjs`.
- Expanded offline tests (`tests/run.sh` 6/6 PASS locally and on `om1`): added `tests/unit.sh`, expanded `tests/compose.sh` to all 8 guests, expanded `tests/syntax.sh` to all scripts + `node --check`, and expanded `tests/tracker.sh`.
- Added `CHANGELOG.md`, updated docs (`README.md`, `docs/running.md`, `docs/how-to.md`, `docs/usermanual/06-tracker-and-tests.md`), tagged & released `v1.0.0`, and synced `om1` to `origin/main` (zero `lin-*` VMs running locally or on `om1`).
Completed 2026-12-05:
- `c107c89`: Added SPICE/QXL high-res display (`VM_GRAPHICS`, `VM_VIDEO`, `VM_RES_X`, `VM_RES_Y`), detached `vm.sh view --detach`, virtiofs host share (`VM_SHARE_DIR`, `VM_SHARE_TAG`), Kubuntu `spice-vdagent`, and offline `tests/libvirt.sh` (7th suite in `tests/run.sh`).
- `8781368`: Added `EXTRA_ROLES` support in `config.env`/`provision.sh` and `roles/game-dev.sh` (live-validated 2026-12-06 on Ubuntu 24.04 `game-dev`: Node `v22.23.5`, Chrome `158.0.8127.107`, `ffmpeg 6.1.1`, `ImageMagick 6.9.12-98`, `Inkscape 1.2.2`, `Blender 4.0.2`, `xvfb-run`, `vulkaninfo`; `DEVVM_GAME_DEV_GODOT=1` live-validated 2026-12-10 on `game-dev-godot-test`: Godot `4.7.2.stable.official.ed1daf0bf`, `--headless --version` OK), plus live-validated `arch-dev` (`7.3.6-arch1-2`) and `fedora-dev` (`7.2.11-300.fc45`, SELinux `Enforcing`).
- `8ccec2b`: Stubbed `virt-install` in `tests/libvirt.sh` for CI runners (`ubuntu-latest`) and verified under restricted `PATH`.
- Updated `CHANGELOG.md`, synced docs (`README.md`, `docs/running.md`, `docs/how-to.md`, `docs/usermanual/06-tracker-and-tests.md`), passed `tests/run.sh` (7/7), pushed `main`, and tagged/published `v1.1.0`.
Completed 2026-12-10:
- Synced `om1` to `v1.1.0` (`2e9ed72`) and verified 7/7 offline suites pass cleanly (`debian-dev` and `ubuntu-dev` untouched).
- Decoupled core `lin-devvm` from game-dev/Godot: added `ROLE_DIRS`, `resolve_role()`, and `compose_provision_script()` with generic non-core `DEVVM_*` env forwarding in `lib/common.sh`/`config.env`/`provision.sh`, and removed hardcoded `game-factory` text from `roles/game-dev.sh`.
- Expanded `tests/unit.sh` and `tests/compose.sh` to cover `ROLE_DIRS` precedence/validation, generic `DEVVM_*` forwarding + core var protection, dynamic extra-role composition, and core decoupling assertions (`tests/run.sh` 7/7 PASS).
- Live-validated opt-in Godot (`GUEST=ubuntu ROLE=dev EXTRA_ROLES=game-dev DEVVM_GAME_DEV_GODOT=1`) on ephemeral `lin-godot-test`: `guest: DONE`, `ldd` all libs found, `godot --version` (`4.7.2.stable.official.ed1daf0bf`), `godot --headless --quit` exit 0, Node `v22.24.0`, Chrome `159.0.8154.58`, then destroyed (`virsh` clean).
- Synced docs and `CHANGELOG.md` (`## Unreleased`).
Completed 2026-12-16:
- Fixed `tests/tracker.sh` proxy leakage (`unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY`) so loopback `curl` checks pass with host `http_proxy` set, and refreshed `.tracker/tests.json` (`7/7` passing).
- Promoted `CHANGELOG.md` `## Unreleased` to `## v1.2.0 — 2026-12-16`, tagged `v1.2.0`, and pushed `main` + `v1.2.0` to `origin` after `bash tests/run.sh` (`7/7`).

## Next steps
None — `main` and `v1.2.0` verified and pushed to `origin` (publish GitHub release / sync `om1` if desired).
