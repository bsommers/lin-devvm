#!/usr/bin/env bash
# Offline unit tests for lib/libvirt.sh display/graphics/virtiofs virt-install argv generation.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL libvirt: $*" >&2; exit 1; }

export HOME="$TMP/home"
mkdir -p "$HOME/.ssh" "$TMP/stage" "$TMP/cache" "$TMP/share" "$TMP/bin"
printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKey test@host\n' > "$HOME/.ssh/id_lindevvm.pub"
printf 'user-data\n' > "$TMP/stage/user-data"
printf 'meta-data\n' > "$TMP/stage/meta-data"

cat > "$TMP/bin/qemu-img" <<'SH'
#!/usr/bin/env bash
if [[ "${1:-}" == info ]]; then
  echo "file format: qcow2"
fi
exit 0
SH
cat > "$TMP/bin/xorriso" <<'SH'
#!/usr/bin/env bash
while [[ $# -gt 0 ]]; do
  if [[ "$1" == -o && -n "${2:-}" ]]; then touch "$2"; break; fi
  shift
done
exit 0
SH
cat > "$TMP/bin/virt-install" <<'SH'
#!/usr/bin/env bash
exit 0
SH
chmod +x "$TMP/bin/qemu-img" "$TMP/bin/xorriso" "$TMP/bin/virt-install"
PATH="$TMP/bin:$PATH"

run_dry_hv() {
  (
    export HV_DRYRUN=1 IMAGE_OFFLINE=1 IMAGE_CACHE="$TMP/cache"
    for kv in "$@"; do
      export "${kv?}"
    done
    # shellcheck source=/dev/null
    source "$ROOT/config.env"
    # shellcheck source=/dev/null
    source "$ROOT/lib/libvirt.sh"
    mkdir -p "$VM_DIR"
    printf 'dummy\n' > "$IMAGE_CACHE/$IMAGE_FILE"
    sum="$(sha256sum "$IMAGE_CACHE/$IMAGE_FILE" | awk '{print $1}')"
    export IMAGE_SUMS="sha256:$sum"
    hv_create "$TMP/stage"
  )
}

# 1. Default graphics/video (backward compatible VNC + virtio)
out="$(run_dry_hv GUEST=ubuntu)"
printf '%s\n' "$out" | grep -qxF 'vnc,listen=127.0.0.1' || fail "default graphics not vnc"
printf '%s\n' "$out" | grep -qxF 'model.type=virtio' || fail "default video not virtio"
if printf '%s\n' "$out" | grep -q 'spicevmc\|virtiofs'; then
  fail "default args unexpectedly included spicevmc or virtiofs"
fi
echo "ok   default VNC + virtio args"

# 2. SPICE + QXL + explicit 2560x1440 resolution
out="$(run_dry_hv GUEST=kubuntu DESKTOP=1 VM_GRAPHICS=spice VM_VIDEO=qxl VM_RES_X=2560 VM_RES_Y=1440)"
printf '%s\n' "$out" | grep -qxF 'spice,listen=127.0.0.1' || fail "spice graphics missing"
printf '%s\n' "$out" | grep -qxF 'model.type=qxl,model.ram=65536,model.vram=65536,model.vgamem=65536,xpath0.set=./model/resolution/@x=2560,xpath1.set=./model/resolution/@y=1440' || fail "qxl 2560x1440 video arg mismatch"
printf '%s\n' "$out" | grep -qxF 'spicevmc,target.type=virtio,target.name=com.redhat.spice.0' || fail "spicevmc channel missing"
echo "ok   SPICE + QXL 2560x1440 args"

# 3. Optional virtiofs host share
out="$(run_dry_hv GUEST=ubuntu VM_SHARE_DIR="$TMP/share" VM_SHARE_TAG=worksrc)"
printf '%s\n' "$out" | grep -qxF 'source.type=memfd,access.mode=shared' || fail "memfd memorybacking missing"
printf '%s\n' "$out" | grep -qxF "type=mount,accessmode=passthrough,driver.type=virtiofs,source.dir=$TMP/share,target=worksrc" || fail "virtiofs filesystem arg mismatch"
echo "ok   virtiofs share args"

echo "PASS libvirt"
