#!/usr/bin/env bash
# Compose the guest provision script like provision.sh does and syntax-check it.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rc=0
req_guest="${GUEST:-}"

compose_script() {
  local g="$1" role="$2" web="$3" out="$4" extra="${5:-}"
  (
    export GUEST="$g" ROLE="$role" WEB="$web" EXTRA_ROLES="$extra"
    # shellcheck source=/dev/null
    source "$HERE/config.env" || exit 1
    compose_provision_script > "$out" || exit 1
    bash -n "$out"
  )
}

if [[ -n "$req_guest" ]]; then
  if [[ ! -r "$HERE/guests/$req_guest/guest.env" ]]; then echo "SKIP: guests/$req_guest/guest.env not present"; exit 0; fi
  target_guests=("$req_guest")
else
  target_guests=()
  for d in "$HERE"/guests/*/; do
    [[ -d "$d" ]] && target_guests+=("$(basename "$d")")
  done
fi

for G in "${target_guests[@]}"; do
  for role in dev ai; do for web in 0 1; do
    out="$(mktemp)"
    if compose_script "$G" "$role" "$web" "$out"; then
      echo "ok   $G role=$role web=$web"
    else
      echo "FAIL $G role=$role web=$web"; rc=1
    fi
    rm -f "$out"
  done; done
done

# Decoupling checks: provision.sh delegates to compose_provision_script; core has zero game-dev/Godot coupling.
grep -q 'compose_provision_script' "$HERE/provision.sh" || { echo "FAIL provision.sh does not call compose_provision_script"; rc=1; }
for core_f in "$HERE/provision.sh" "$HERE/config.env" "$HERE/lib/common.sh"; do
  if grep -qE 'GODOT|GAME_DEV|game-dev' "$core_f"; then
    echo "FAIL core coupling detected in $core_f"; rc=1
  fi
done

# Generic external role resolution (ROLE_DIRS) + DEVVM_* forwarding + core var protection.
ext_dir="$(mktemp -d)"
cat > "$ext_dir/custom-role.sh" <<'EXT'
devvm_step "custom-role: external marker"
EXT
out="$(mktemp)"
if ROLE_DIRS="$ext_dir" DEVVM_CUSTOM_FLAG=1 DEVVM_CUSTOM_MSG="hello world" DEVVM_ROLE=spoofed \
   compose_script ubuntu dev 0 "$out" custom-role \
   && grep -q 'custom-role: external marker' "$out" \
   && grep -qxF 'export DEVVM_CUSTOM_FLAG=1' "$out" \
   && grep -qxF 'export DEVVM_CUSTOM_MSG=hello\ world' "$out" \
   && grep -qxF 'export DEVVM_ROLE=dev' "$out" \
   && ! grep -qxF 'export DEVVM_ROLE=spoofed' "$out" \
   && [[ "$(grep -n 'custom-role: external marker' "$out" | cut -d: -f1)" -gt "$(grep -n '"dev: base tools"' "$out" | cut -d: -f1)" ]]; then
  echo "ok   external role (ROLE_DIRS) + generic DEVVM_* forwarding"
else
  echo "FAIL external role (ROLE_DIRS) + generic DEVVM_* forwarding"; rc=1
fi
rm -rf "$ext_dir" "$out"

# Built-in extra roles dynamically composed on top of dev (+ generic forwarding for game-dev opt-ins).
for rf in "$HERE"/roles/*.sh; do
  rname="$(basename "$rf" .sh)"
  case "$rname" in dev|ai|web) continue ;; esac
  out="$(mktemp)"
  if [[ "$rname" == game-dev ]]; then
    if DEVVM_GAME_DEV_GODOT=1 DEVVM_GAME_DEV_GODOT_VERSION=4.7.2 compose_script ubuntu dev 0 "$out" "$rname" \
       && grep -q 'game-dev: Node 22 LTS' "$out" \
       && grep -qxF 'export DEVVM_GAME_DEV_GODOT=1' "$out" \
       && grep -qxF 'export DEVVM_GAME_DEV_GODOT_VERSION=4.7.2' "$out" \
       && [[ "$(grep -n 'game-dev: build' "$out" | cut -d: -f1)" -gt "$(grep -n '"dev: base tools"' "$out" | cut -d: -f1)" ]]; then
      echo "ok   ubuntu role=dev extra=$rname"
    else
      echo "FAIL ubuntu role=dev extra=$rname"; rc=1
    fi
  elif compose_script ubuntu dev 0 "$out" "$rname"; then
    echo "ok   ubuntu role=dev extra=$rname"
  else
    echo "FAIL ubuntu role=dev extra=$rname"; rc=1
  fi
  rm -f "$out"
done

# Verify OMARCHY_* env forwarding in both compose_provision_script (lib/common.sh) and composed output.
for v in OMARCHY_REF OMARCHY_REPO OMARCHY_USER_NAME OMARCHY_USER_EMAIL; do
  grep -q "$v" "$HERE/lib/common.sh" || { echo "FAIL lib/common.sh missing $v"; rc=1; }
done
out="$(mktemp)"
if OMARCHY_REF=custom-ref OMARCHY_REPO=https://example.com/omarchy.git \
   OMARCHY_USER_NAME="Jane Doe" OMARCHY_USER_EMAIL="jane@example.com" \
   compose_script omarchy dev 0 "$out" \
   && grep -qxF "export OMARCHY_REF=custom-ref" "$out" \
   && grep -qxF "export OMARCHY_REPO=https://example.com/omarchy.git" "$out" \
   && grep -qxF "export OMARCHY_USER_NAME=Jane\\ Doe" "$out" \
   && grep -qxF "export OMARCHY_USER_EMAIL=jane@example.com" "$out"; then
  echo "ok   omarchy env forwarding"
else
  echo "FAIL omarchy env forwarding"; rc=1
fi
rm -f "$out"
exit $rc
