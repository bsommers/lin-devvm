# shellcheck shell=bash
# Helpers shared by provision.sh, vm.sh and the backend.

# Escape a value for use as a sed replacement with the | delimiter.
esc() { printf '%s' "$1" | sed 's/[&|\\]/\\&/g'; }

# Stable small integer (0..898) derived from a VM name, so several VMs never collide on ports/MACs.
vm_slot() { echo $(( $(printf '%s' "$1" | cksum | cut -d' ' -f1) % 899 )); }

# Locally administered MAC for QEMU's user-mode NIC.
vm_mac() {
  local s h; s="$(vm_slot "$1")"; h=$(( $(printf '%s' "$1" | cksum | cut -d' ' -f1) % 256 ))
  printf '52:54:00:%02x:%02x:%02x' $((s % 256)) $((s / 256)) "$h"
}

# Resolve a role script path across ROLE_DIRS (colon-separated, searched first) and $HERE/roles.
resolve_role() {
  local name="$1" d dirs=()
  [[ "$name" =~ ^[a-z0-9_-]+$ ]] || return 1
  if [[ -n "${ROLE_DIRS:-}" ]]; then
    local IFS=:
    read -r -a dirs <<< "$ROLE_DIRS"
    for d in "${dirs[@]}"; do
      [[ -n "$d" && -r "$d/$name.sh" ]] && { printf '%s\n' "$d/$name.sh"; return 0; }
    done
  fi
  [[ -r "$HERE/roles/$name.sh" ]] && { printf '%s\n' "$HERE/roles/$name.sh"; return 0; }
  return 1
}

# Compose the in-guest provision script on stdout (used by provision.sh and tests/compose.sh).
compose_provision_script() {
  local v r role_path
  echo '#!/usr/bin/env bash'
  for v in GUEST GUEST_FAMILY ROLE WEB ADMIN_USER AGENT_USER WEB_PASS WEB_PORT_GUEST DESKTOP DESKTOP_ENV DATA_DISK_GB VM_NAME; do
    printf 'export DEVVM_%s=%q\n' "$v" "${!v:-}"
  done
  for v in OMARCHY_REF OMARCHY_REPO OMARCHY_USER_NAME OMARCHY_USER_EMAIL; do
    [[ -n "${!v:-}" ]] && printf 'export %s=%q\n' "$v" "${!v}"
  done
  while IFS= read -r v; do
    [[ "$v" =~ ^DEVVM_[A-Z0-9_]+$ ]] || continue
    case "$v" in
      DEVVM_GUEST|DEVVM_GUEST_FAMILY|DEVVM_ROLE|DEVVM_WEB|DEVVM_ADMIN_USER|DEVVM_AGENT_USER|DEVVM_WEB_PASS|DEVVM_WEB_PORT_GUEST|DEVVM_DESKTOP|DEVVM_DESKTOP_ENV|DEVVM_DATA_DISK_GB|DEVVM_VM_NAME) continue ;;
    esac
    [[ -n "${!v:-}" ]] && printf 'export %s=%q\n' "$v" "${!v}"
  done < <({ compgen -e DEVVM_ || true; } | LC_ALL=C sort)
  cat "$HERE/guest/common.sh"
  [[ -r "$HERE/guests/$GUEST/setup.sh" ]] && cat "$HERE/guests/$GUEST/setup.sh"
  role_path="$(resolve_role "$ROLE")" || return 1
  cat "$role_path"
  for r in ${EXTRA_ROLES:-}; do
    role_path="$(resolve_role "$r")" || return 1
    cat "$role_path"
  done
  [[ "${WEB:-0}" == 1 ]] && cat "$HERE/roles/web.sh"
  echo 'devvm_finish'
}
