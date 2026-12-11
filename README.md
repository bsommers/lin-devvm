# lin-devvm

Unattended **Linux dev VMs** on a Linux host: rootless KVM via libvirt, vendor cloud images + cloud-init, everything reachable **only over SSH** (ports bound to `127.0.0.1`). Sibling of [win-devvm](../win-devvm).

| `GUEST` | Base | Notes |
|---|---|---|
| `ubuntu` | Ubuntu 24.04 | default |
| `kubuntu` | Ubuntu 24.04 + `kubuntu-desktop` | KDE Plasma (`./vm.sh view`) |
| `debian` | Debian 13 | genericcloud |
| `fedora` | Fedora 45 | |
| `arch` | Arch Linux | rolling image |
| `omarchy` | Arch base; Omarchy installer **blocked** (needs limine+btrfs, see `guests/omarchy/setup.sh`) | boots, SSH, tools, web IDE work; no Hyprland desktop |
| `opensuse` | Tumbleweed | |
| `rocky` | Rocky 10 | |

## Roles
- `ROLE=dev` (default): interactive workstation (`dev` user, sudo, toolchains).
- `ROLE=ai`: **dedicated AI-coding VM**. Separate unprivileged `agent` user (no sudo, can't read `dev`'s home) runs unattended agents; `dev` is for interactive work. Node + Claude Code, tmux, gh, uv preinstalled; `devvm-agent-run` starts resource-limited agent sessions. `/work` is a persistent data disk, so if the VM gets gummed up, `./vm.sh reset` rebuilds the system disk from the cloud image and keeps `/work`.
- `EXTRA_ROLES`: space-separated roles appended after `ROLE` (for example `ROLE=dev EXTRA_ROLES=game-dev`). Roles resolve via `ROLE_DIRS` (colon-separated external role directories searched first, keeping domain tooling independent of `lin-devvm`) before built-in `roles/`, and any non-core `DEVVM_*` host env var is forwarded automatically. `game-dev` adds a game build/test host: Node 22 LTS in `/usr/local` (sha256-verified), Chrome (Chromium elsewhere), ffmpeg, ImageMagick, Inkscape, Blender, xvfb, Mesa Vulkan; `DEVVM_GAME_DEV_GODOT=1` adds the Godot 4 editor (sha512-verified, `DEVVM_GAME_DEV_GODOT_VERSION`, default 4.7.2). Live-validated on Ubuntu 24.04 (Node, Chrome, ffmpeg, ImageMagick, Inkscape, Blender, xvfb-run, vulkaninfo, and Godot `4.7.2.stable` `--version` / `--headless --quit`).
- `WEB=1`: also install a browser IDE (code-server) bound to guest loopback with a **plain password** (`WEB_PASS`, default `devvm`). It is reached only through an SSH tunnel: `./vm.sh web` -> `http://127.0.0.1:<WEB_PORT>` (a second instance for `agent` at +1000 in the ai role).

## Quickstart
```
GUEST=fedora ROLE=ai WEB=1 ./provision.sh
GUEST=fedora ROLE=ai WEB=1 ./vm.sh wait
GUEST=fedora ROLE=ai ./vm.sh ssh            # interactive user
GUEST=fedora ROLE=ai ./vm.sh ssh --agent    # unattended-agent user
GUEST=fedora ROLE=ai WEB=1 ./vm.sh web      # tunnel to the browser IDE
```
Use the same `GUEST/ROLE/VM_NAME` env for `vm.sh` as for `provision.sh` (VM name defaults to `lin-$GUEST-$ROLE`; ports derive from it so VMs coexist).

## vm.sh
`start stop kill status wait view ip ssh [--agent] web push pull checkpoint [name] rollback [name] reset list destroy`. `provision.sh --force` recreates everything; `--reset` keeps the data disk.

## Layout
`config.env` defaults · `provision.sh`/`vm.sh` · `lib/` (libvirt, cloud-init seed, image cache with sha256/sha512 verification) · `guest/common.sh` (in-guest helpers, state file `/var/lib/devvm-state`) · `guests/<name>/guest.env` (+`setup.sh`) · `roles/{dev,ai,web,game-dev}.sh` · `tools/` + `.tracker/` (local progress page) · `tests/`.

## Validation status (live boots, `ROLE=ai WEB=1`)
ubuntu, kubuntu (KDE installed), debian, fedora (SELinux enforcing), arch, rocky, opensuse: reach DONE with SSH, agent/dev isolation, /work disk and loopback-only web IDE. omarchy: provisions as Arch but its own installer refuses cloud images. `ROLE=dev` (ubuntu: dev user with sudo, no agent user, toolchains) and checkpoint/rollback (file written after the checkpoint is gone after rollback) are live-validated. Multi-VM coexistence is verified both offline (`tests/multivm.sh`) and live (`tests/live-multivm.sh`: concurrent `ubuntu/dev` + `debian/ai` with simultaneous SSH, `push`/`pull`, and `vm.sh web` tunnels).

## Documentation
| Doc | Contents |
|---|---|
| [docs/README.md](docs/README.md) | index + reading order |
| [docs/purpose.md](docs/purpose.md) | problem, tenets, threat model |
| [docs/architecture.md](docs/architecture.md) | design, provisioning flow, diagrams |
| [docs/running.md](docs/running.md) | prerequisites, every variable, CLI reference |
| [docs/how-to.md](docs/how-to.md) | recipes |
| [docs/usermanual/](docs/usermanual/README.md) | 7-chapter user manual incl. troubleshooting/FAQ |

## Tracker
`tools/track.sh serve` -> http://127.0.0.1:4790 : plan, event feed, guest list, live `lin-*` VM state, test results.

## Security notes
Lab use. The default web password is public in this repo; override `WEB_PASS`. Nothing listens beyond `127.0.0.1` on the host; SSH is key-only (key `~/.ssh/id_lindevvm`). Omarchy/KDE guests are slow without 3D acceleration.
## Tests
`tests/run.sh` (syntax + shellcheck + `node --check`, guest contract, 32-matrix script composition + `ROLE_DIRS` / generic `DEVVM_*` / built-in extra roles + core decoupling checks + `OMARCHY_*` env forwarding, `tests/unit.sh`, `tests/libvirt.sh`, offline multi-VM collision check `tests/multivm.sh`, tracker). Opt-in live KVM tests: `tests/live-multivm.sh` and `tests/live-agent.sh`. Live-validated: 7/8 guests `ROLE=ai WEB=1`, `ROLE=dev`, `game-dev` (incl. `DEVVM_GAME_DEV_GODOT=1`), `checkpoint`/`rollback`, `reset` preserving `/work`, concurrent multi-VM coexistence (local + `om1` Arch/Omarchy host), `devvm-agent-run` (scoped + fallback), and `devvm-agent@.service.example` (local + `om1`).
