# shellcheck shell=bash
# roles/game-dev.sh - game build/test host (headless screenshots, asset pipelines, packaging). Meant as an extra role on
# top of dev: ROLE=dev EXTRA_ROLES=game-dev. Node 22 LTS goes to /usr/local (sha256-verified tarball), ahead of distro node.
# DEVVM_GAME_DEV_GODOT=1 also installs the Godot 4 editor (version DEVVM_GAME_DEV_GODOT_VERSION, default 4.7.2).
devvm_step "game-dev: build, media and headless-GPU packages"
case "$DEVVM_GUEST_FAMILY" in
  debian) pkg_install git rsync curl ca-certificates xz-utils unzip ffmpeg imagemagick xvfb xauth mesa-vulkan-drivers vulkan-tools libgl1-mesa-dri fonts-dejavu-core
          pkg_try inkscape blender ;;
  rhel)   pkg_install git rsync curl ca-certificates xz unzip ImageMagick xorg-x11-server-Xvfb mesa-vulkan-drivers vulkan-tools mesa-dri-drivers
          pkg_try ffmpeg ffmpeg-free inkscape blender ;;
  arch)   pkg_install git rsync curl ca-certificates xz unzip ffmpeg imagemagick xorg-server-xvfb vulkan-radeon vulkan-intel vulkan-tools mesa
          pkg_try inkscape blender ;;
  suse)   pkg_install git rsync curl ca-certificates xz unzip ImageMagick xvfb-run Mesa-vulkan-device-select vulkan-tools Mesa-dri
          pkg_try ffmpeg inkscape blender ;;
esac

devvm_step "game-dev: Chrome/Chromium for headless screenshots"
if ! have google-chrome && ! have chromium && ! have chromium-browser; then
  if [[ "$DEVVM_GUEST_FAMILY" == debian && "$(uname -m)" == x86_64 ]]; then
    # Ubuntu's chromium is a snap shim; Google's .deb is a plain package and adds its own signed apt repo for updates.
    t_="$(mktemp -d)"
    if retry 3 curl -fsSL -o "$t_/chrome.deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb; then
      retry 3 apt-get -y install "$t_/chrome.deb" || devvm_warn "google-chrome install failed"
    fi
    rm -rf "$t_"; unset t_
  fi
  have google-chrome || pkg_try chromium chromium-browser
fi

devvm_step "game-dev: Node 22 LTS"
case "$(uname -m)" in x86_64) narch=x64 ;; aarch64) narch=arm64 ;; *) narch="" ;; esac
nmajor="$( (/usr/local/bin/node --version 2>/dev/null || echo v0) | sed 's/^v\([0-9]*\).*/\1/')"
if [[ -n "$narch" ]] && (( nmajor < 22 )); then
  nbase="https://nodejs.org/dist/latest-v22.x"; nsha=""; nfile=""
  read -r nsha nfile < <(curl -fsSL "$nbase/SHASUMS256.txt" 2>/dev/null | awk -v a="linux-$narch.tar.xz" '$2 ~ a"$" {print $1, $2; exit}') || true
  if [[ "$nsha" =~ ^[0-9a-fA-F]{64}$ && "$nfile" =~ ^[A-Za-z0-9._-]+$ ]]; then
    t_="$(mktemp -d)"
    if retry 3 curl -fsSL "$nbase/$nfile" -o "$t_/$nfile" && echo "${nsha,,}  $t_/$nfile" | sha256sum -c - >/dev/null; then
      tar -xJf "$t_/$nfile" --strip-components=1 -C /usr/local --exclude CHANGELOG.md --exclude README.md --exclude LICENSE
    else
      devvm_warn "node 22 tarball download/verify failed"
    fi
    rm -rf "$t_"; unset t_
  else
    devvm_warn "could not resolve the Node 22 LTS tarball"
  fi
fi
/usr/local/bin/node --version >/dev/null 2>&1 || devvm_warn "Node 22 not installed; distro node may be too old for game-factory"
unset narch nmajor nbase nsha nfile

if [[ "${DEVVM_GAME_DEV_GODOT:-0}" == 1 ]]; then
  gv="${DEVVM_GAME_DEV_GODOT_VERSION:-4.7.2}"
  devvm_step "game-dev: Godot $gv (optional)"
  if [[ "$gv" =~ ^[0-9]+(\.[0-9]+){1,2}$ && "$(uname -m)" == x86_64 ]]; then
    gz="Godot_v${gv}-stable_linux.x86_64.zip" gu="https://github.com/godotengine/godot/releases/download/${gv}-stable"
    t_="$(mktemp -d)"
    if retry 3 curl -fsSL -o "$t_/$gz" "$gu/$gz" && retry 3 curl -fsSL -o "$t_/SHA512-SUMS.txt" "$gu/SHA512-SUMS.txt" \
       && (cd "$t_" && grep " $gz\$" SHA512-SUMS.txt | sha512sum -c - >/dev/null); then
      mkdir -p /opt/godot && unzip -oq "$t_/$gz" -d /opt/godot && chmod 755 "/opt/godot/Godot_v${gv}-stable_linux.x86_64"
      ln -sfn "/opt/godot/Godot_v${gv}-stable_linux.x86_64" /usr/local/bin/godot
    else
      devvm_warn "Godot $gv download/verify failed (non-fatal)"
    fi
    rm -rf "$t_"; unset t_ gz gu
  else
    devvm_warn "Godot: unsupported version '$gv' or arch $(uname -m)"
  fi
  unset gv
fi

devvm_step "game-dev: headless display defaults"
cat > /etc/profile.d/game-dev.sh <<'PROF'
# Software Vulkan/GL fallback works without a GPU; use `xvfb-run -a <cmd>` for tools that need an X display.
export PATH="/usr/local/bin:$PATH"
PROF
