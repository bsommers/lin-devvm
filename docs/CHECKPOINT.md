# Checkpoint (2026-12-02)
Repo https://github.com/bsommers/lin-devvm (public, main).
Live boot-tested ROLE=ai WEB=1: ubuntu, kubuntu(KDE ok), debian, fedora, arch, rocky, opensuse -> DONE, isolation ok, web IDE loopback-only. omarchy: Arch base OK, Omarchy install.sh blocked by its guard (limine+btrfs) - documented partial.
Fixes prior round: q35 machine forced (rocky), secure-boot off for arch/omarchy, SELinux bin_t relabel of code-server node (fedora/rocky), EPEL best-effort htop/ripgrep (rocky), sha512 sums (debian).
Validated 2026-11-25: ROLE=dev (ubuntu) live, checkpoint/rollback, reset confirmation (YES=1 skips). Desktop console password verified live on kubuntu (passwd -S = P; sddm greeter up after first reboot).
Completed 2026-12-02:
- Housekeeping: destroyed all 9 stopped `lin-*` test VMs (~20 GB reclaimed; 177G -> 197G free on /; zero `lin-*` domains/dirs remain).
- Pushed `c5a6ac6` and `1919c36` to `origin/main` (remote synced at `1919c36` before today's local commit).
- Forwarded `OMARCHY_REF`, `OMARCHY_REPO`, `OMARCHY_USER_NAME`, `OMARCHY_USER_EMAIL` in `provision.sh` and verified in `tests/compose.sh`.
- Added offline `tests/multivm.sh` (in `tests/run.sh`, 11 configurations checked) and opt-in live `tests/live-multivm.sh`; ran `IMAGE_OFFLINE=1 bash tests/live-multivm.sh` -> PASS (`lin-multi-a` ubuntu/dev + `lin-multi-b` debian/ai concurrent provision/wait/isolation/push-pull/web tunnels on 127.0.0.1:18343,18365,19365, then cleaned up).
Open scope decision: Omarchy remains documented as partial/Arch-base-only (ISO/btrfs install path not added).
