# Agent Instructions

## Project Context

Nix Home Manager dotfiles and NixOS system config. Cross-platform: macOS (aarch64-darwin)
and Linux (x86_64-linux).

**Activation:** `make home-switch` (`PROFILE` from `.env` or hostname)
or `make host-switch` (`HOST` from hostname)

**Profiles:** `shopify` (macOS), `personal` (Linux), `odin` (Linux), `loki` (Linux)

**Layout:**

- `flake.nix` — `homeConfigurations`, `nixosConfigurations`, and dev shell
- `home/*.nix` / `home/*/default.nix` — one module per tool
- `hosts/<hostname>/` — NixOS system config per host
- One nixpkgs per machine (mixed GTK/glib versions crash apps): odin uses `nixos-unstable`
  for NixOS and Home Manager; other profiles use `nixpkgs-unstable`

**Conventions:**

- Platform-specific: `lib.mkIf` with `isDarwin` / `pkgs.stdenv.hostPlatform.isLinux`
- Per-machine values come from `extraSpecialArgs` in flake.nix
- `hardware-configuration.nix`: use `lib.mkForce` to override, don't edit directly

## Code Standards

Run `make check` before committing. Run `make fmt` to auto-format.
Run `make help` for all targets.
