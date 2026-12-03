#!/usr/bin/env bash
# Opt-in live KVM multi-VM coexistence test (not run in CI; requires /dev/kvm).
# Provisions two VMs concurrently, waits for DONE, verifies isolation, push/pull, and simultaneous web tunnels.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

GUEST_A="${GUEST_A:-ubuntu}"; ROLE_A="${ROLE_A:-dev}"; VM_NAME_A="${VM_NAME_A:-lin-multi-a}"
GUEST_B="${GUEST_B:-debian}"; ROLE_B="${ROLE_B:-ai}";  VM_NAME_B="${VM_NAME_B:-lin-multi-b}"
RAM_MB="${VM_RAM_MB:-4096}"; VCPUS="${VM_VCPUS:-2}"
OFFLINE="${IMAGE_OFFLINE:-0}"

TMP="$(mktemp -d)"
WEB_PID_A=""
WEB_PID_B=""

vm_env_a=(GUEST="$GUEST_A" ROLE="$ROLE_A" WEB=1 VM_NAME="$VM_NAME_A" VM_RAM_MB="$RAM_MB" VM_VCPUS="$VCPUS" IMAGE_OFFLINE="$OFFLINE")
vm_env_b=(GUEST="$GUEST_B" ROLE="$ROLE_B" WEB=1 VM_NAME="$VM_NAME_B" VM_RAM_MB="$RAM_MB" VM_VCPUS="$VCPUS" IMAGE_OFFLINE="$OFFLINE")

cleanup() {
  local rc=$?
  [[ -n "$WEB_PID_A" ]] && kill "$WEB_PID_A" 2>/dev/null || true
  [[ -n "$WEB_PID_B" ]] && kill "$WEB_PID_B" 2>/dev/null || true
  wait "$WEB_PID_A" "$WEB_PID_B" 2>/dev/null || true
  printf 'y\n' | env "${vm_env_a[@]}" "$ROOT/vm.sh" destroy >/dev/null 2>&1 || true
  printf 'y\n' | env "${vm_env_b[@]}" "$ROOT/vm.sh" destroy >/dev/null 2>&1 || true
  rm -rf "$TMP"
  exit "$rc"
}
trap cleanup EXIT

echo "== provision $VM_NAME_A ($GUEST_A/$ROLE_A) and $VM_NAME_B ($GUEST_B/$ROLE_B) concurrently"
env "${vm_env_a[@]}" "$ROOT/provision.sh" --force >"$TMP/prov-a.log" 2>&1 &
p_a=$!
env "${vm_env_b[@]}" "$ROOT/provision.sh" --force >"$TMP/prov-b.log" 2>&1 &
p_b=$!
wait "$p_a" || { cat "$TMP/prov-a.log" >&2; exit 1; }
wait "$p_b" || { cat "$TMP/prov-b.log" >&2; exit 1; }

echo "== wait for DONE concurrently"
env "${vm_env_a[@]}" "$ROOT/vm.sh" wait >"$TMP/wait-a.log" 2>&1 &
w_a=$!
env "${vm_env_b[@]}" "$ROOT/vm.sh" wait >"$TMP/wait-b.log" 2>&1 &
w_b=$!
wait "$w_a" || { cat "$TMP/wait-a.log" >&2; exit 1; }
wait "$w_b" || { cat "$TMP/wait-b.log" >&2; exit 1; }

echo "== verify vm.sh list shows both running"
list_out="$(env "${vm_env_a[@]}" "$ROOT/vm.sh" list)"
echo "$list_out"
echo "$list_out" | grep -qE "[[:space:]]${VM_NAME_A}[[:space:]]+running" || { echo "FAIL $VM_NAME_A not running" >&2; exit 1; }
echo "$list_out" | grep -qE "[[:space:]]${VM_NAME_B}[[:space:]]+running" || { echo "FAIL $VM_NAME_B not running" >&2; exit 1; }

echo "== verify distinct hostnames and role isolation"
host_a="$(env "${vm_env_a[@]}" "$ROOT/vm.sh" ssh hostname)"
host_b="$(env "${vm_env_b[@]}" "$ROOT/vm.sh" ssh hostname)"
[[ "$host_a" == "$VM_NAME_A" ]] || { echo "FAIL hostname A=$host_a expected $VM_NAME_A" >&2; exit 1; }
[[ "$host_b" == "$VM_NAME_B" ]] || { echo "FAIL hostname B=$host_b expected $VM_NAME_B" >&2; exit 1; }

if env "${vm_env_a[@]}" "$ROOT/vm.sh" ssh 'id agent' >/dev/null 2>&1; then
  echo "FAIL $VM_NAME_A (role=dev) unexpectedly has agent user" >&2; exit 1
fi
env "${vm_env_a[@]}" "$ROOT/vm.sh" ssh 'sudo -n true'
agent_who="$(env "${vm_env_b[@]}" "$ROOT/vm.sh" ssh --agent whoami)"
[[ "$agent_who" == agent ]] || { echo "FAIL $VM_NAME_B --agent whoami=$agent_who" >&2; exit 1; }
env "${vm_env_b[@]}" "$ROOT/vm.sh" ssh 'mountpoint -q /work'

echo "== verify push/pull isolation"
printf 'payload-a-%s\n' "$VM_NAME_A" > "$TMP/in-a"
printf 'payload-b-%s\n' "$VM_NAME_B" > "$TMP/in-b"
env "${vm_env_a[@]}" "$ROOT/vm.sh" push "$TMP/in-a" /tmp/mvm-probe
env "${vm_env_b[@]}" "$ROOT/vm.sh" push "$TMP/in-b" /tmp/mvm-probe
env "${vm_env_a[@]}" "$ROOT/vm.sh" pull /tmp/mvm-probe "$TMP/out-a"
env "${vm_env_b[@]}" "$ROOT/vm.sh" pull /tmp/mvm-probe "$TMP/out-b"
cmp -s "$TMP/in-a" "$TMP/out-a" || { echo "FAIL push/pull mismatch on $VM_NAME_A" >&2; exit 1; }
cmp -s "$TMP/in-b" "$TMP/out-b" || { echo "FAIL push/pull mismatch on $VM_NAME_B" >&2; exit 1; }

echo "== verify concurrent vm.sh web tunnels (loopback-only)"
# shellcheck disable=SC2016
web_a="$(cd "$ROOT" && env "${vm_env_a[@]}" bash -c 'source ./config.env; echo "$WEB_PORT"')"
# shellcheck disable=SC2016
web_b="$(cd "$ROOT" && env "${vm_env_b[@]}" bash -c 'source ./config.env; echo "$WEB_PORT"')"
web_b_agent=$((web_b + 1000))

env "${vm_env_a[@]}" "$ROOT/vm.sh" web >"$TMP/web-a.log" 2>&1 &
WEB_PID_A=$!
env "${vm_env_b[@]}" "$ROOT/vm.sh" web >"$TMP/web-b.log" 2>&1 &
WEB_PID_B=$!

for port in "$web_a" "$web_b" "$web_b_agent"; do
  ok=0
  for _ in $(seq 1 30); do
    if ss -ltnH | awk '{print $4}' | grep -qx "127.0.0.1:$port"; then
      ok=1; break
    fi
    sleep 0.5
  done
  [[ "$ok" == 1 ]] || { echo "FAIL tunnel port 127.0.0.1:$port did not listen" >&2; exit 1; }
  non_lo="$(ss -ltnH | awk -v s=":$port\$" '$4 ~ s && $4 !~ /^127\.0\.0\.1:/ {print $4}')"
  [[ -z "$non_lo" ]] || { echo "FAIL port $port exposed beyond 127.0.0.1: $non_lo" >&2; exit 1; }
  code="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port/")"
  [[ "$code" == 200 || "$code" == 302 ]] || { echo "FAIL HTTP $code on 127.0.0.1:$port/" >&2; exit 1; }
  echo "ok   web tunnel 127.0.0.1:$port HTTP $code"
done

echo "PASS live-multivm ($VM_NAME_A + $VM_NAME_B)"
