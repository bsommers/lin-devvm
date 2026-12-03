#!/usr/bin/env bash
# Opt-in live KVM test for ROLE=ai agent runtime paths (not run in CI; requires /dev/kvm):
#   1. devvm-agent-run normal (systemd-run --user --scope) path as agent and via dev sudo
#   2. devvm-agent-run fallback path when systemd-run --user is unavailable
#   3. /etc/devvm/devvm-agent@.service.example enable/start/hardening properties/disable
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

GUEST="${GUEST:-ubuntu}"; ROLE=ai; WEB=0; VM_NAME="${VM_NAME:-lin-agent-test}"
RAM_MB="${VM_RAM_MB:-4096}"; VCPUS="${VM_VCPUS:-2}"; OFFLINE="${IMAGE_OFFLINE:-0}"

vm_env=(GUEST="$GUEST" ROLE="$ROLE" WEB="$WEB" VM_NAME="$VM_NAME" VM_RAM_MB="$RAM_MB" VM_VCPUS="$VCPUS" IMAGE_OFFLINE="$OFFLINE")
TMP="$(mktemp -d)"

cleanup() {
  local rc=$?
  printf 'y\n' | env "${vm_env[@]}" "$ROOT/vm.sh" destroy >/dev/null 2>&1 || true
  rm -rf "$TMP"
  exit "$rc"
}
trap cleanup EXIT

echo "== provision $VM_NAME ($GUEST/ai)"
env "${vm_env[@]}" "$ROOT/provision.sh" --force >"$TMP/prov.log" 2>&1 || { cat "$TMP/prov.log" >&2; exit 1; }
env "${vm_env[@]}" "$ROOT/vm.sh" wait

echo "== check 1a: devvm-agent-run normal (systemd-run --user --scope) as agent"
out_a="$(env "${vm_env[@]}" "$ROOT/vm.sh" ssh --agent 'devvm-agent-run -n scope-agent -m 512M -c 50% -- sleep 120' 2>&1)"
echo "$out_a"
echo "$out_a" | grep -qF "started tmux session 'scope-agent' as agent" || { echo "FAIL missing started message" >&2; exit 1; }
if echo "$out_a" | grep -qF "warn: systemd-run --user unavailable"; then
  echo "FAIL unexpected fallback in normal agent path" >&2; exit 1
fi
env "${vm_env[@]}" "$ROOT/vm.sh" ssh --agent 'tmux has-session -t scope-agent && tmux kill-session -t scope-agent'

echo "== check 1b: devvm-agent-run via dev (sudo -n -u agent)"
out_d="$(env "${vm_env[@]}" "$ROOT/vm.sh" ssh 'devvm-agent-run -n scope-dev -m 512M -c 50% -- sleep 120' 2>&1)"
echo "$out_d"
echo "$out_d" | grep -qF "started tmux session 'scope-dev' as agent" || { echo "FAIL missing started message via dev" >&2; exit 1; }
env "${vm_env[@]}" "$ROOT/vm.sh" ssh --agent 'tmux has-session -t scope-dev && tmux kill-session -t scope-dev'

echo "== check 2: devvm-agent-run fallback path (no user systemd bus)"
out_fb="$(env "${vm_env[@]}" "$ROOT/vm.sh" ssh --agent 'env -u DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR=/nonexistent devvm-agent-run -n fallback-test -- sleep 120' 2>&1)"
echo "$out_fb"
echo "$out_fb" | grep -qF "warn: systemd-run --user unavailable; running without limits" || { echo "FAIL missing fallback warning" >&2; exit 1; }
echo "$out_fb" | grep -qF "started tmux session 'fallback-test' as agent" || { echo "FAIL missing fallback started message" >&2; exit 1; }
env "${vm_env[@]}" "$ROOT/vm.sh" ssh --agent 'tmux has-session -t fallback-test && tmux kill-session -t fallback-test'

echo "== check 3: /etc/devvm/devvm-agent@.service.example"
# shellcheck disable=SC2016
env "${vm_env[@]}" "$ROOT/vm.sh" ssh '
  set -e
  sudo cp /etc/devvm/devvm-agent@.service.example /etc/systemd/system/devvm-agent@.service
  sudo systemctl daemon-reload
  sudo systemctl enable --now devvm-agent@agent
  st="$(systemctl is-active devvm-agent@agent)"
  echo "service status: $st"
  [ "$st" = active ]
  props="$(systemctl show devvm-agent@agent -p MemoryMax -p TasksMax -p ProtectSystem -p NoNewPrivileges)"
  echo "$props"
  echo "$props" | grep -qxF "ProtectSystem=strict"
  echo "$props" | grep -qxF "NoNewPrivileges=yes"
  echo "$props" | grep -qxF "TasksMax=2048"
  sudo systemctl disable --now devvm-agent@agent
  if systemctl is-active --quiet devvm-agent@agent; then
    echo "FAIL service still active after disable --now" >&2; exit 1
  fi
  echo "service after disable: $(systemctl is-active devvm-agent@agent || true)"
'

echo "PASS live-agent ($VM_NAME)"
