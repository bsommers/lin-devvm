#!/usr/bin/env bash
# Compose the guest provision script like provision.sh does and syntax-check it.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rc=0
req_guest="${GUEST:-}"

compose_script() {
  local g="$1" role="$2" web="$3" out="$4"
  (
    export GUEST="$g" ROLE="$role" WEB="$web"
    # shellcheck source=/dev/null
    source "$HERE/config.env" || exit 1
    {
      echo '#!/usr/bin/env bash'
      for v in GUEST GUEST_FAMILY ROLE WEB ADMIN_USER AGENT_USER WEB_PASS WEB_PORT_GUEST DESKTOP DESKTOP_ENV DATA_DISK_GB VM_NAME; do
        printf 'export DEVVM_%s=%q\n' "$v" "${!v:-}"
      done
      for v in OMARCHY_REF OMARCHY_REPO OMARCHY_USER_NAME OMARCHY_USER_EMAIL; do
        [[ -n "${!v:-}" ]] && printf 'export %s=%q\n' "$v" "${!v}"
      done
      cat "$HERE/guest/common.sh"
      [[ -r "$HERE/guests/$GUEST/setup.sh" ]] && cat "$HERE/guests/$GUEST/setup.sh"
      cat "$HERE/roles/$ROLE.sh"
      [[ "$WEB" == 1 ]] && cat "$HERE/roles/web.sh"
      echo 'devvm_finish'
    } > "$out"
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

# Verify OMARCHY_* env forwarding in both composed output and provision.sh.
for v in OMARCHY_REF OMARCHY_REPO OMARCHY_USER_NAME OMARCHY_USER_EMAIL; do
  grep -q "$v" "$HERE/provision.sh" || { echo "FAIL provision.sh missing $v"; rc=1; }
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
