# Checkpoint (2026-12-03)
Repo https://github.com/bsommers/lin-devvm (public, main).
Live boot-tested ROLE=ai WEB=1: ubuntu, kubuntu(KDE ok), debian, fedora, arch, rocky, opensuse -> DONE, isolation ok, web IDE loopback-only. omarchy: Arch base OK, Omarchy install.sh blocked by its guard (limine+btrfs).
Fixes prior round: q35 machine forced (rocky), secure-boot off for arch/omarchy, SELinux bin_t relabel of code-server node (fedora/rocky), EPEL best-effort htop/ripgrep (rocky), sha512 sums (debian).
Validated 2026-11-25: ROLE=dev (ubuntu) live, checkpoint/rollback, reset confirmation (YES=1 skips). Desktop console password verified live on kubuntu (passwd -S = P; sddm greeter up after first reboot).
Completed 2026-12-02:
- Housekeeping: destroyed all 9 stopped `lin-*` test VMs (~20 GB reclaimed; 177G -> 197G free on /; zero `lin-*` domains/dirs remain).
- Pushed `c5a6ac6` and `1919c36` to `origin/main`.
- Forwarded `OMARCHY_REF`, `OMARCHY_REPO`, `OMARCHY_USER_NAME`, `OMARCHY_USER_EMAIL` in `provision.sh` and verified in `tests/compose.sh`.
- Added offline `tests/multivm.sh` (in `tests/run.sh`, 11 configurations checked) and opt-in live `tests/live-multivm.sh`; ran `IMAGE_OFFLINE=1 bash tests/live-multivm.sh` -> PASS (`lin-multi-a` ubuntu/dev + `lin-multi-b` debian/ai, then cleaned up).
- Cross-host validation on `om1` (Omarchy 4.5.0 / Arch-based host, `~/src/infra/lin-devvm` synced to `6e31f08`): `tests/run.sh` 5/5 PASS + cold-start `tests/live-multivm.sh` PASS, cleaned up (`lin-*` domains/dirs empty; Ubuntu + Debian images cached in `~/.cache/lin-devvm/images`).
Completed 2026-12-03:
- Omarchy guest scope decision closed: stays documented as partial / Arch-base-only (no ISO/btrfs provisioning path planned).
- Added opt-in `tests/live-agent.sh` and ran `IMAGE_OFFLINE=1 bash tests/live-agent.sh` -> PASS (`lin-agent-test` ubuntu/ai: `devvm-agent-run` `systemd-run --user --scope` as `agent` and via `dev`, fallback warning path with `DBUS_SESSION_BUS_ADDRESS` unset + `XDG_RUNTIME_DIR=/nonexistent`, and `/etc/devvm/devvm-agent@.service.example` active + hardening properties + clean disable, then destroyed).
- Updated `docs/running.md`, `docs/usermanual/03-the-ai-coding-vm.md`, `README.md`, and pushed `main` to `origin/main`.
- Added `Host om1 om1.local` (`IdentityFile ~/.ssh/id_monster`) to `~/.ssh/config` (zero `lin-*` VMs running locally or on `om1`).
