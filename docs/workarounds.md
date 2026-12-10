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
| WA-11 | Kawagoe has BBEdit 16.1.1 instead of nixpkgs' 16.1 (`hosts/Kawagoe/default.nix`, an overlay); since 2026-11-25 | The update, NixOS/nixpkgs#592814, is open and will take a while to reach nixos-unstable | The lock's nixpkgs has `bbedit` 16.1.1 or newer |
| WA-13 | Kawagoe has Secretive 4.1.0 instead of nixpkgs' 4.0.0 (`hosts/Kawagoe/default.nix`, an overlay); since 2026-12-10 | 4.1.0 adds ECDSA P-384 keys in the Secure Enclave, wanted for the community builders' key; the update, NixOS/nixpkgs#599666, is merged but not yet in nixos-unstable | The lock's nixpkgs has `secretive` 4.1.0 or newer |

Removed: WA-1, the broadcom-sta install fix, and WA-2, mcp-nixos on mcp
1.x, both with the lock update of 2026-10-29; WA-7, zapfast built with the
system's OpenSSL, with the lock update of 2026-11-13; WA-10, paperless-ngx
with torch relaxed, with the lock update of 2026-11-18; WA-6, Beszel's tests
skipped on Kawagoe, with the lock update of 2026-11-20; WA-8, BBEdit 16.1
from an overlay, with the lock update of 2026-11-24; WA-9, AppCleaner
without `__MACOSX`, with the lock update of 2026-12-04; WA-12, OpenMW
built from an overlay, with the lock update of 2026-12-09.

## Pins

| ID | What and where | Why | Revisit when |
|---|---|---|---|
| WA-3 | CI runs on `ubuntu-24.04` and `ubuntu-24.04-arm`, not `ubuntu-latest` (`.github/workflows/`); since 2026-10-27 (#103) | The step that lets Nix's build sandbox create namespaces is specific to Ubuntu 24.04's AppArmor | Moving to a newer Ubuntu image: check that the sandbox step still applies, or what replaces it. |
| WA-4 | Kawagoe's CI job runs on `macos-26` (`.github/workflows/ci.yml`); since 2026-10-27 (#103) | It builds Kawagoe's system on Kawagoe's macOS version | Kawagoe moves to a new macOS: bump it to match. |
| WA-5 | Forgejo is `pkgs.forgejo`, the current release, not the module's long-term one (`hosts/Ginza/default.nix`); since 2026-10-19 (#81) | The long-term release is older and refuses the database, which a newer Forgejo has already migrated | Only if we want the long-term releases again: possible once one is at least as new as the database. |
