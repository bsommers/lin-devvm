#!/usr/bin/env bash
# Offline multi-VM coexistence check: verify derived VM_NAME, VM_DIR, ports, and MACs never collide.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

declare -A seen_name=() seen_dir=() seen_ssh=() seen_web=() seen_agent_web=() seen_mac=()
specs=(
  "arch:ai:"
  "debian:ai:"
  "fedora:ai:"
  "kubuntu:ai:"
  "omarchy:ai:"
  "opensuse:ai:"
  "rocky:ai:"
  "ubuntu:ai:"
  "ubuntu:dev:"
  "ubuntu:dev:lin-multi-a"
  "debian:ai:lin-multi-b"
)

for spec in "${specs[@]}"; do
  IFS=: read -r g r name <<<"$spec"
  line="$(
    cd "$ROOT"
    export GUEST="$g" ROLE="$r" WEB=1
    if [[ -n "$name" ]]; then export VM_NAME="$name"; else unset VM_NAME; fi
    # shellcheck source=/dev/null
    source "$ROOT/config.env"
    printf '%s|%s|%s|%s|%s|%s\n' "$VM_NAME" "$VM_DIR" "$VM_SLOT" "$SSH_PORT" "$WEB_PORT" "$VM_MAC"
  )"
  IFS='|' read -r out_name out_dir out_slot out_ssh out_web out_mac <<<"$line"
  web_agent=$((out_web + 1000))

  [[ -n "${seen_name[$out_name]:-}" ]] && { echo "FAIL duplicate VM_NAME $out_name" >&2; exit 1; }
  [[ -n "${seen_dir[$out_dir]:-}" ]] && { echo "FAIL duplicate VM_DIR $out_dir" >&2; exit 1; }
  [[ -n "${seen_ssh[$out_ssh]:-}" ]] && { echo "FAIL duplicate SSH_PORT $out_ssh ($out_name vs ${seen_ssh[$out_ssh]})" >&2; exit 1; }
  [[ -n "${seen_web[$out_web]:-}" ]] && { echo "FAIL duplicate WEB_PORT $out_web ($out_name vs ${seen_web[$out_web]})" >&2; exit 1; }
  [[ -n "${seen_agent_web[$web_agent]:-}" ]] && { echo "FAIL duplicate agent WEB_PORT $web_agent ($out_name vs ${seen_agent_web[$web_agent]})" >&2; exit 1; }
  [[ -n "${seen_mac[$out_mac]:-}" ]] && { echo "FAIL duplicate VM_MAC $out_mac ($out_name vs ${seen_mac[$out_mac]})" >&2; exit 1; }

  (( out_ssh >= 2300 && out_ssh <= 3198 )) || { echo "FAIL SSH_PORT out of range: $out_ssh ($out_name)" >&2; exit 1; }
  (( out_web >= 18080 && out_web <= 18978 )) || { echo "FAIL WEB_PORT out of range: $out_web ($out_name)" >&2; exit 1; }
  (( web_agent >= 19080 && web_agent <= 19978 )) || { echo "FAIL agent WEB_PORT out of range: $web_agent ($out_name)" >&2; exit 1; }
  [[ "$out_mac" =~ ^52:54:00:[0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2}$ ]] || { echo "FAIL bad VM_MAC $out_mac ($out_name)" >&2; exit 1; }

  seen_name[$out_name]=1
  seen_dir[$out_dir]=1
  seen_ssh[$out_ssh]="$out_name"
  seen_web[$out_web]="$out_name"
  seen_agent_web[$web_agent]="$out_name"
  seen_mac[$out_mac]="$out_name"
  echo "ok   $out_name slot=$out_slot ssh=$out_ssh web=$out_web,$web_agent mac=$out_mac"
done
echo "PASS multivm (${#specs[@]} distinct configurations)"
