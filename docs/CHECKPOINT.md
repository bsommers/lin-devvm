# Checkpoint (2026-11-24)
Repo https://github.com/bsommers/lin-devvm (public, main).
Live boot-tested ROLE=ai WEB=1: ubuntu, kubuntu(KDE ok), debian, fedora, arch, rocky, opensuse -> DONE, isolation ok, web IDE loopback-only. omarchy: Arch base OK, Omarchy install.sh blocked by its guard (limine+btrfs) - documented partial.
Fixes this round: q35 machine forced (rocky), secure-boot off for arch/omarchy, SELinux bin_t relabel of code-server node (fedora/rocky), EPEL best-effort htop/ripgrep (rocky), sha512 sums (debian).
Test VMs lin-*-ai are stopped (state ~/vms/lin-*-ai; `vm.sh destroy` to reclaim disk).
Validated 2026-11-25: ROLE=dev (ubuntu) live, checkpoint/rollback. Untested: desktop console password fix (kubuntu), formal multi-VM test.
Known gaps: OMARCHY_* env not forwarded; reset wipes /home (now warns + prompts; YES=1 skips). Desktop guests now get WEB_PASS as console password (guest/common.sh devvm_finish; code written, not live-verified). Uncommitted: that change, vm.sh reset prompt, docs.
