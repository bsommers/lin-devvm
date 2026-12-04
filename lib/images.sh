#!/usr/bin/env bash
# lib/images.sh - cached, checksum-verified image download + qcow2 overlays.
# Sourced; no top-level side effects. Logging goes to stderr.

IMAGE_CACHE="${IMAGE_CACHE:-$HOME/.cache/lin-devvm/images}"

_img_log() { printf '[images] %s\n' "$*" >&2; }

# _img_sha256 <file> -> hex digest
_img_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

# _img_sha512 <file> -> hex digest
_img_sha512() {
  if command -v sha512sum >/dev/null 2>&1; then
    sha512sum "$1" | awk '{print $1}'
  else
    shasum -a 512 "$1" | awk '{print $1}'
  fi
}

# _img_parse_sums <sums-file> <file-name> -> hash on stdout (empty if absent)
# Handles "<hash>  <name>", "<hash> *<name>", "SHA256 (<name>) = <hash>", and "SHA512 (<name>) = <hash>".
_img_parse_sums() {
  awk -v n="$2" '
    ($1 == "SHA256" || $1 == "SHA512") && $2 == "(" n ")" && $3 == "=" { print $4; exit }
    $1 ~ /^[0-9a-fA-F]+$/ && (length($1) == 64 || length($1) == 128) { f=$2; sub(/^\*/, "", f); if (f == n) { print $1; exit } }
  ' "$1"
}

# _img_key: stdin -> filesystem-safe key
_img_key() { tr -c 'A-Za-z0-9' '_'; }

# _img_expected <sums-spec> <file-name> -> expected hash on stdout
_img_expected() {
  local spec="$1" name="$2" sums h
  case "$spec" in
    sha256:*) printf '%s\n' "${spec#sha256:}"; return 0 ;;
    sha512:*) printf '%s\n' "${spec#sha512:}"; return 0 ;;
  esac
  sums="$IMAGE_CACHE/.sums-$(printf '%s' "$spec" | _img_key)"
  if [ "${IMAGE_OFFLINE:-0}" != 1 ]; then
    if curl -fsSL "$spec" -o "$sums.tmp"; then
      mv "$sums.tmp" "$sums"
    else
      rm -f "$sums.tmp"
      [ -f "$sums" ] || { _img_log "cannot fetch sums $spec"; return 1; }
      _img_log "sums fetch failed; using cached copy"
    fi
  fi
  [ -f "$sums" ] || { _img_log "no cached sums for $spec (offline)"; return 1; }
  h="$(_img_parse_sums "$sums" "$name")"
  [ -n "$h" ] || { _img_log "no checksum for $name in $spec"; return 1; }
  printf '%s\n' "$h"
}

_img_digest() {
  if [ "$2" = 128 ]; then _img_sha512 "$1"; else _img_sha256 "$1"; fi
}

# image_fetch <url> <file-name> <sums-url|sha256:hex|sha512:hex> -> prints cached path
# A *.xz name is verified, then decompressed alongside; the decompressed path is printed.
image_fetch() {
  [ $# -eq 3 ] || { _img_log "usage: image_fetch url name sums"; return 2; }
  local url="$1" name="$2" spec="$3" dest part want got
  mkdir -p "$IMAGE_CACHE" || return 1
  dest="$(cd "$IMAGE_CACHE" && pwd)/$name"
  want="$(_img_expected "$spec" "$name")" || return 1
  want="$(printf '%s' "$want" | tr 'A-F' 'a-f')"
  case "$want" in
    *[!0-9a-f]*|'') _img_log "invalid checksum for $name"; return 1 ;;
  esac
  if [ "${#want}" -ne 64 ] && [ "${#want}" -ne 128 ]; then
    _img_log "invalid checksum length (${#want}) for $name"
    return 1
  fi
  if [ -f "$dest" ]; then
    got="$(_img_digest "$dest" "${#want}")"
    if [ "$got" != "$want" ]; then
      _img_log "checksum mismatch for cached $name (want $want got $got); removing"
      rm -f "$dest"
      [ "${IMAGE_OFFLINE:-0}" != 1 ] || return 1
    fi
  fi
  if [ ! -f "$dest" ]; then
    if [ "${IMAGE_OFFLINE:-0}" = 1 ]; then _img_log "offline and $name not cached"; return 1; fi
    part="$dest.part"
    _img_log "downloading $url"
    curl -fL -C - --retry 3 -o "$part" "$url" >&2 || { _img_log "download failed"; return 1; }
    got="$(_img_digest "$part" "${#want}")"
    if [ "$got" != "$want" ]; then
      _img_log "checksum mismatch for $name (want $want got $got); removing"
      rm -f "$part"
      return 1
    fi
    mv -f "$part" "$dest" || return 1
  fi
  _img_log "verified $name"
  case "$name" in
    *.xz)   # checksum covers the .xz; decompress once next to it (xz -k keeps the verified original)
      command -v xz >/dev/null 2>&1 || { _img_log "xz not found"; return 1; }
      if [ ! -f "${dest%.xz}" ]; then
        _img_log "decompressing $name"
        xz -dkc "$dest" > "${dest%.xz}.part" && mv "${dest%.xz}.part" "${dest%.xz}" \
          || { rm -f "${dest%.xz}.part"; _img_log "decompress failed"; return 1; }
      fi
      dest="${dest%.xz}" ;;
  esac
  printf '%s\n' "$dest"
}

# image_overlay <base-image> <out.qcow2> <size-GB>
image_overlay() {
  [ $# -eq 3 ] || { _img_log "usage: image_overlay base out size-GB"; return 2; }
  local base="$1" out="$2" size="$3" fmt abs
  [ -f "$base" ] || { _img_log "base image missing: $base"; return 1; }
  abs="$(cd "$(dirname "$base")" && pwd)/$(basename "$base")"
  fmt="$(qemu-img info "$abs" | awk '/^file format:/{print $3; exit}')"
  [ -n "$fmt" ] || { _img_log "cannot detect format of $abs"; return 1; }
  qemu-img create -q -f qcow2 -F "$fmt" -b "$abs" "$out" "${size}G" >&2
}
