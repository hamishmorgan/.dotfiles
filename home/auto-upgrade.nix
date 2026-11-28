# Daily Home Manager upgrade from GitHub main (Linux only).
#
# CI (.github/workflows/update-flake-lock.yml) updates and verifies flake.lock
# at 03:00 UTC. This timer fast-forwards the local checkout and activates the
# profile. Pulling the checkout (not building from github:) matters because
# some config symlinks into it, e.g. niri's config.kdl on odin.
#
# Headless hosts need `loginctl enable-linger <user>` so the timer runs
# without a login (loki: loki-stack/host/install does this).
{
  lib,
  pkgs,
  isDarwin,
  enableAutoUpgrade,
  dotfilesPath,
  profile,
  ...
}:

let
  homeUpgrade = pkgs.writeShellApplication {
    name = "home-upgrade";
    runtimeInputs = with pkgs; [
      git
      coreutils
    ];
    text = ''
      # Use the host's own nix (NixOS system, or e.g. Determinate on Ubuntu),
      # not a copy from nixpkgs that may not match the daemon.
      export PATH="/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:$PATH"

      cd ${dotfilesPath}

      # Never touch local work: skip if dirty or if local main has unpushed
      # commits. Staleness alerts (odin update-status, loki-health) report it.
      if [ -n "$(git status --porcelain)" ]; then
        echo "checkout is dirty; skipping"
        exit 0
      fi

      # A Persistent catch-up run fires early in boot, before the network is
      # up, and user units can't order after network-online.target. Retry.
      for _ in $(seq 10); do
        git fetch --quiet origin main && break
        sleep 30
      done
      git fetch --quiet origin main

      if [ -n "$(git rev-list origin/main..HEAD)" ]; then
        echo "local main has unpushed commits; skipping"
        exit 0
      fi
      git merge --ff-only --quiet origin/main

      out=$(nix build .#homeConfigurations.${profile}.activationPackage --no-link --print-out-paths)
      export HOME_MANAGER_BACKUP_EXT="hm-bak"
      "$out/activate"
    '';
  };
in
lib.mkIf (enableAutoUpgrade && !isDarwin) {
  systemd.user = {
    services.home-upgrade = {
      Unit.Description = "Pull dotfiles and activate Home Manager (${profile})";
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe homeUpgrade;
      };
    };
    timers.home-upgrade = {
      Unit.Description = "Daily Home Manager upgrade";
      Timer = {
        OnCalendar = "05:30";
        RandomizedDelaySec = "15min";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
