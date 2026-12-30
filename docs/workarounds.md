# Workarounds and pins

Every temporary fix in this repository, and every version pinned for a
reason, with what makes it removable. Check the list after each lock
update: a fix that outlives its reason is easy to forget.

- **Adding**: a change that adds a temporary fix or a pin adds its row
  here in the same pull request, and marks the code with a `TEMPORARY`
  comment that names the row's ID.
- **Removing**: once the condition is met, remove the code and the row
  together, with the ID in the commit message. IDs are not reused.

## Temporary fixes

| ID | What and where | Why | Remove when |
|---|---|---|---|
| WA-18 | mcp-nixos may use local networking in macOS's build sandbox (`modules/home-manager/claude-code.nix`); since 2026-12-27 | Some of its tests listen on localhost, which the sandbox blocks | mcp-nixos's own flake builds on macOS without it |
| WA-19 | Kawagoe builds RetroArch from `hosts/Kawagoe/pkgs/retroarch-bare/`, and its bsnes and mGBA cores with a one-line fix (`hosts/Kawagoe/retroarch.nix`); since 2026-12-30 | nixpkgs' RetroArch doesn't build on macOS, and those cores ask for a macOS version that is too old | The lock's nixpkgs has a `retroarch-bare` that isn't marked broken on macOS: remove the overlay, `hosts/Kawagoe/pkgs/` and the core fixes, and list the cores as Aurora does |
| WA-20 | Updates don't restart systemd-networkd on Nara (`modules/nixos/hetzner.nix`); since 2026-12-30 | After a restart, networkd sets a route that is already there and seems to wait for the kernel to announce it, which it doesn't do for an identical route. The network works, but its setup never finishes and `systemd-networkd-wait-online` fails | `sudo systemctl restart systemd-networkd` on Nara ends with `networkctl` showing the interface as configured (if it doesn't, reboot) |

Removed: WA-1, the broadcom-sta install fix, and WA-2,
mcp-nixos on mcp 1.x, both with the lock update of 2026-10-29; WA-7,
zapfast built with the system's OpenSSL, with the lock update of
2026-11-13; WA-10, paperless-ngx with torch relaxed, with the lock update
of 2026-11-18; WA-6, Beszel's tests skipped on Kawagoe, with the lock
update of 2026-11-20; WA-8, BBEdit 16.1 from an overlay, with the lock
update of 2026-11-24; WA-9, AppCleaner without `__MACOSX`, with the lock
update of 2026-12-04; WA-12, OpenMW built from an overlay, with the lock
update of 2026-12-09; WA-11, BBEdit 16.1.1, and WA-13, Secretive 4.1.0,
both from overlays, with the lock update of 2026-12-14; WA-14, impacto
and its libraries built from an overlay, with the lock update of
2026-12-25; WA-16 and WA-17, tests skipped in two of mcp-nixos's
dependencies, when it moved to its own flake on 2026-12-27; WA-15,
proton-vpn without the check of its Python metadata, with the lock update
of 2026-12-30.

## Pins

| ID | What and where | Why | Revisit when |
|---|---|---|---|
| WA-3 | CI runs on `ubuntu-24.04` and `ubuntu-24.04-arm`, not `ubuntu-latest` (`.github/workflows/`); since 2026-10-27 (#103) | The step that lets Nix's build sandbox create namespaces is specific to Ubuntu 24.04's AppArmor | Moving to a newer Ubuntu image: check that the sandbox step still applies, or what replaces it. |
| WA-4 | Kawagoe's CI job runs on `macos-26` (`.github/workflows/ci.yml`); since 2026-10-27 (#103) | It builds Kawagoe's system on Kawagoe's macOS version | Kawagoe moves to a new macOS: bump it to match. |
| WA-5 | Forgejo is `pkgs.forgejo`, the current release, not the module's long-term one (`hosts/Ginza/default.nix`); since 2026-10-19 (#81) | The long-term release is older and refuses the database, which a newer Forgejo has already migrated | Only if we want the long-term releases again: possible once one is at least as new as the database. |
