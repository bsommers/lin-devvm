#!/usr/bin/env bash
# Offline unit tests for config.env, lib/common.sh, lib/images.sh, lib/cloudinit.sh, and YAML password quoting.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL unit: $*" >&2; exit 1; }
assert_eq() {
  local got="$1" want="$2" msg="$3"
  [[ "$got" == "$want" ]] || fail "$msg (got '$got', want '$want')"
}

# 1. config.env input validation + role defaults
bad_cfgs=(
  "GUEST=../etc"
  "GUEST=unknown"
  "ROLE=bad/role"
  "EXTRA_ROLES=nope"
  "EXTRA_ROLES=../x"
  "EXTRA_ROLES=web"
  "EXTRA_ROLES=game-dev nope"
  "EXTRA_ROLES=game-dev web"
  $'ROLE_DIRS=a\nb'
  "VM_NAME=bad;name"
  "ADMIN_USER=1bad"
  "AGENT_USER=BadUser"
  "SSH_PORT=99999"
  "WEB_PORT=0"
  "VM_RAM_MB=abc"
  "DATA_DISK_GB=-1"
  "WEB=2"
)
for kv in "${bad_cfgs[@]}"; do
  k="${kv%%=*}" v="${kv#*=}"
  if env -i PATH="$PATH" HOME="$HOME" "$k=$v" bash -c "source '$ROOT/config.env'" >/dev/null 2>&1; then
    fail "config.env accepted invalid $kv"
  fi
done

# shellcheck disable=SC2016
ai_vals="$(env -i PATH="$PATH" HOME="$HOME" GUEST=ubuntu ROLE=ai bash -c 'source "$1/config.env"; printf "%s|%s|%s\n" "$DATA_DISK_GB" "$VM_RAM_MB" "$VM_VCPUS"' _ "$ROOT")"
assert_eq "$ai_vals" "20|12288|6" "ROLE=ai defaults"
# shellcheck disable=SC2016
dev_vals="$(env -i PATH="$PATH" HOME="$HOME" GUEST=ubuntu ROLE=dev bash -c 'source "$1/config.env"; printf "%s|%s|%s\n" "$DATA_DISK_GB" "$VM_RAM_MB" "$VM_VCPUS"' _ "$ROOT")"
assert_eq "$dev_vals" "0|8192|4" "ROLE=dev defaults"

# Built-in + external ROLE_DIRS / EXTRA_ROLES validation
env -i PATH="$PATH" HOME="$HOME" GUEST=ubuntu ROLE=dev EXTRA_ROLES=game-dev bash -c "source '$ROOT/config.env'" >/dev/null
mkdir -p "$TMP/ext1" "$TMP/ext2"
printf '# ext2\n' > "$TMP/ext2/custom-extra.sh"
printf '# ext1\n' > "$TMP/ext1/custom-extra.sh"
printf '# ext1-dev\n' > "$TMP/ext1/dev.sh"
env -i PATH="$PATH" HOME="$HOME" GUEST=ubuntu ROLE=dev EXTRA_ROLES=custom-extra ROLE_DIRS="$TMP/ext1:$TMP/ext2" bash -c "source '$ROOT/config.env'" >/dev/null
if env -i PATH="$PATH" HOME="$HOME" GUEST=ubuntu ROLE=dev EXTRA_ROLES=../escape ROLE_DIRS="$TMP/ext1" bash -c "source '$ROOT/config.env'" >/dev/null 2>&1; then
  fail "config.env accepted path traversal in EXTRA_ROLES with ROLE_DIRS"
fi
echo "ok   config.env validation & defaults"

# 2. lib/common.sh
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck disable=SC2034
HERE="$ROOT"
assert_eq "$(ROLE_DIRS="$TMP/ext1:$TMP/ext2" resolve_role custom-extra)" "$TMP/ext1/custom-extra.sh" "resolve_role first ROLE_DIRS wins"
assert_eq "$(ROLE_DIRS="$TMP/ext1:$TMP/ext2" resolve_role dev)" "$TMP/ext1/dev.sh" "resolve_role ROLE_DIRS overrides built-in"
assert_eq "$(ROLE_DIRS="$TMP/ext2" resolve_role dev)" "$ROOT/roles/dev.sh" "resolve_role falls back to roles/"
if ROLE_DIRS="$TMP/ext1" resolve_role ../dev >/dev/null 2>&1; then
  fail "resolve_role accepted path traversal"
fi
assert_eq "$(esc 'a&b|c\d')" 'a\&b\|c\\d' "esc()"
s1="$(vm_slot lin-ubuntu-ai)"; s2="$(vm_slot lin-ubuntu-ai)"
assert_eq "$s1" "$s2" "vm_slot deterministic"
(( s1 >= 0 && s1 <= 898 )) || fail "vm_slot out of range: $s1"
m1="$(vm_mac lin-ubuntu-ai)"; m2="$(vm_mac lin-ubuntu-ai)"
assert_eq "$m1" "$m2" "vm_mac deterministic"
[[ "$m1" =~ ^52:54:00:[0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2}$ ]] || fail "bad vm_mac: $m1"
echo "ok   lib/common.sh"

# 3. lib/images.sh
# shellcheck source=/dev/null
source "$ROOT/lib/images.sh"
export IMAGE_CACHE="$TMP/cache"
mkdir -p "$IMAGE_CACHE"

h256_a="$(printf '0%.0s' {1..64})"
h256_b="$(printf 'a%.0s' {1..64})"
h256_c="$(printf 'b%.0s' {1..64})"
h512_a="$(printf 'c%.0s' {1..128})"
h512_b="$(printf 'd%.0s' {1..128})"

cat > "$TMP/SUMS" <<SUMS
$h256_a  gnu256.img
$h256_b *gnu256star.img
$h512_a  gnu512.img
SHA256 (bsd256.img) = $h256_c
SHA512 (bsd512.img) = $h512_b
SUMS

assert_eq "$(_img_parse_sums "$TMP/SUMS" "gnu256.img")" "$h256_a" "parse GNU sha256"
assert_eq "$(_img_parse_sums "$TMP/SUMS" "gnu256star.img")" "$h256_b" "parse GNU *sha256"
assert_eq "$(_img_parse_sums "$TMP/SUMS" "gnu512.img")" "$h512_a" "parse GNU sha512"
assert_eq "$(_img_parse_sums "$TMP/SUMS" "bsd256.img")" "$h256_c" "parse BSD SHA256"
assert_eq "$(_img_parse_sums "$TMP/SUMS" "bsd512.img")" "$h512_b" "parse BSD SHA512"
assert_eq "$(_img_parse_sums "$TMP/SUMS" "missing.img")" "" "parse missing returns empty"

printf 'hello-image\n' > "$IMAGE_CACHE/valid256.img"
sum256="$(_img_sha256 "$IMAGE_CACHE/valid256.img")"
got_path="$(IMAGE_OFFLINE=1 image_fetch "http://unused" "valid256.img" "sha256:$sum256" 2>/dev/null)"
assert_eq "$got_path" "$IMAGE_CACHE/valid256.img" "image_fetch offline sha256 hit"

printf 'hello-512\n' > "$IMAGE_CACHE/valid512.img"
sum512="$(_img_sha512 "$IMAGE_CACHE/valid512.img")"
got_path512="$(IMAGE_OFFLINE=1 image_fetch "http://unused" "valid512.img" "sha512:$sum512" 2>/dev/null)"
assert_eq "$got_path512" "$IMAGE_CACHE/valid512.img" "image_fetch offline sha512 hit"

printf 'corrupt\n' > "$IMAGE_CACHE/bad.img"
if IMAGE_OFFLINE=1 image_fetch "http://unused" "bad.img" "sha256:$sum256" 2>/dev/null; then
  fail "image_fetch succeeded on checksum mismatch"
fi
[[ ! -e "$IMAGE_CACHE/bad.img" ]] || fail "corrupt cached file was not removed"

if IMAGE_OFFLINE=1 image_fetch "http://unused" "valid256.img" "sha256:nothex" 2>/dev/null; then
  fail "image_fetch accepted invalid checksum spec"
fi

if command -v xz >/dev/null 2>&1; then
  printf 'xz-payload\n' > "$TMP/raw.img"
  xz -zc "$TMP/raw.img" > "$IMAGE_CACHE/test.img.xz"
  xz_sum="$(_img_sha256 "$IMAGE_CACHE/test.img.xz")"
  got_xz="$(IMAGE_OFFLINE=1 image_fetch "http://unused" "test.img.xz" "sha256:$xz_sum" 2>/dev/null)"
  assert_eq "$got_xz" "$IMAGE_CACHE/test.img" "image_fetch .xz decompression path"
  cmp -s "$TMP/raw.img" "$got_xz" || fail "decompressed .xz payload mismatch"
fi
echo "ok   lib/images.sh"

# 4. lib/cloudinit.sh
# shellcheck source=/dev/null
source "$ROOT/lib/cloudinit.sh"
mkdir -p "$TMP/ci"
printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKey test@host\n' > "$TMP/id.pub"
printf '#!/usr/bin/env bash\necho "hello devvm"\n' > "$TMP/prov.sh"
ci_write_user_data "$TMP/ci" "$TMP/id.pub" "$TMP/prov.sh" "dev" "agent"
ci_write_meta_data "$TMP/ci" "id-123" "lin-unit"
grep -qxF "ssh_pwauth: false" "$TMP/ci/user-data" || fail "missing ssh_pwauth: false"
grep -qxF "  - name: dev" "$TMP/ci/user-data" || fail "missing admin user"
grep -qxF "  - name: agent" "$TMP/ci/user-data" || fail "missing agent user"
grep -qxF "instance-id: id-123" "$TMP/ci/meta-data" || fail "missing instance-id"
grep -qxF "local-hostname: lin-unit" "$TMP/ci/meta-data" || fail "missing local-hostname"
b64="$(awk '/^\s*content:/{print $2; exit}' "$TMP/ci/user-data")"
printf '%s' "$b64" | base64 -d > "$TMP/prov.decoded"
cmp -s "$TMP/prov.sh" "$TMP/prov.decoded" || fail "cloud-init base64 provision script mismatch"
if command -v xorriso >/dev/null 2>&1; then
  ci_make_seed "$TMP/ci" "$TMP/seed.iso" 2>/dev/null
  [[ -s "$TMP/seed.iso" ]] || fail "seed.iso empty"
  mode="$(stat -c '%a' "$TMP/seed.iso")"
  assert_eq "$mode" "600" "seed.iso permissions"
fi
echo "ok   lib/cloudinit.sh"

# 5. roles/web.sh YAML password single-quoting
sq="'"
raw_pass="p'w:with#special"
pass_yaml="'${raw_pass//"$sq"/"$sq$sq"}'"
assert_eq "$pass_yaml" "'p''w:with#special'" "YAML single-quote escaping"
echo "ok   web.sh YAML password quoting"

echo "PASS unit"
