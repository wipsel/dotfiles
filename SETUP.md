# Dotfiles — setup & conventions

Managed with [chezmoi](https://chezmoi.io). Source of truth: `git@github.com:wipsel/dotfiles.git`.
This repo is **public** — no work secrets, ever (see *Secrets*).

## New machine — the short version
1. Install prerequisites: Claude Code, `chezmoi`, `git`. On Arch: `sudo pacman -S chezmoi git`.
2. `chezmoi init git@github.com:wipsel/dotfiles.git`
   (prompts once for a secret token — leave it blank to set it later).
3. Open Claude Code in a terminal and say: **"set it up for me."**
   Claude runs the `machine-setup` skill — applies configs, drives the package install, installs
   `wt`, and hands back a report of anything left to do by hand (AUR packages, the `hy3` hypr
   plugin, this box's monitor layout, the secret token).

Package install needs `sudo`; Claude can't type your password, so it will ask you to run the
`chezmoi apply` (or `sudo pacman`) step yourself with a leading `!`.

## What lives where
- **Configs** — `dot_config/…`, `dot_claude/…` (chezmoi source layout).
- **Dependencies** — `.chezmoidata/packages.yaml` (declarative). The pacman groups install on
  `chezmoi apply` via `run_onchange_before_install-packages.sh.tmpl`; `aur` / `hyprpm` /
  `external` tools are *reported* by the setup skill, not force-installed.
- **Per-host monitors** — `.chezmoidata/monitors.yaml`, keyed by hostname. Add a new host from
  `hyprctl monitors`.
- **Private repos** — `.chezmoiexternal.toml` clones them over SSH (e.g. `~/.config/herdr-app`
  from `wisse/herdr-config`) and `chezmoi update` pulls them. A clone only happens while the
  target folder doesn't exist: apply before herdr's first start, or move its folder aside first.
- **Per-machine data** — `.chezmoi.toml.tmpl` → generates local `~/.config/chezmoi/chezmoi.toml`
  on `chezmoi init`; never committed.

## Syncthing — `~/Documents/work` between machines
Set up by hand, over the tailnet only. `scripts/setup-syncthing.py` never runs on `chezmoi apply`,
and handles one peer: add any further device in the GUI (http://127.0.0.1:8384).

1. Install it: `sudo pacman -S syncthing` (part of the core packages).
2. Back up `~/Documents/work` on both machines and compare them (`rsync --dry-run -rci --delete` over SSH):
   the first sync merges both sides, and a file that differs ends up as the newest version plus a
   `.sync-conflict` copy.
3. `syncthing generate` creates the keys and config without starting it.
4. From the chezmoi source folder, run
   `scripts/setup-syncthing.py <own-tailnet-ip> <peer-name> <peer-device-id> <peer-tailnet-ip>`
   (IPs from `tailscale status`, the peer's ID from `syncthing device-id` on the peer).
5. Only now `systemctl --user enable --now syncthing`: a first start with the defaults turns on
   public discovery and relays.
6. `loginctl enable-linger`, so it also runs while you are logged out.
7. On the existing peer, add this machine in the GUI: its device ID, address
   `tcp://<own-tailnet-ip>:22000`, and share the `Documents/work` folder with it. When both machines
   are new, run steps 3 to 6 on both instead, generating both IDs first.

Deleted or overwritten files are kept for 30 days in `~/Documents/work/.stversions`, on the machine
that receives the change. Device IDs, IPs and Syncthing's own config and keys stay out of this repo.

## Secrets
Secret values live per-machine in `~/.config/chezmoi/chezmoi.toml` under `[data]` and are read by
templates via their data key. The repo holds only the template. `.chezmoiignore` guards the
Claude Code secrets and work-specific config out of this public repo. Upgrading to `age` / `pass`
is a one-line template change.

## Day to day — the `dotfiles-sync` skill
- Pull: `chezmoi update`.
- Save a local edit: `chezmoi re-add` (Claude's `settings.json` is the exception: edit `dot_claude/modify_settings.json`) → commit (convention below) → push only when you choose.
- See drift: `chezmoi status` / `chezmoi diff`.

## Commit convention
```
<area>: <what changed>

Why: <reason>
Machine: <hostname>   # only when host-specific
```
Small commits, imperative subjects, always a *why*.
