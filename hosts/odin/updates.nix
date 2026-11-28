# Keep odin current without relying on anyone remembering to update it.
#
#   03:00 UTC  CI (update-flake-lock.yml) updates flake.lock, builds, pushes.
#   05:00      nixos-upgrade switches the system to GitHub main.
#   05:15      flatpak-update updates system Flatpaks (NixOS doesn't).
#   05:30      home-upgrade pulls the local checkout and activates Home Manager.
#   login +    update-status warns if the system is stale, an upgrade failed,
#   daily      or a reboot is needed for a new kernel/driver.
#
# All upgrades are Persistent, so they run on the next boot if odin was off.
{
  pkgs,
  lib,
  ...
}:

let
  repo = "/home/hamish/git/github.com/hamishmorgan/.dotfiles";

  # Warn when the running system's nixpkgs is older than this. Upstream
  # channels stall for days at a time (e.g. near releases), so a tighter
  # limit only nags; pipeline failures are caught by the is-failed checks.
  maxAgeDays = 7;

  notify = "${lib.getExe pkgs.libnotify} --app-name=odin-updates";

  homeUpgrade = pkgs.writeShellApplication {
    name = "home-upgrade";
    runtimeInputs = with pkgs; [
      git
      nix
      coreutils
      gnused
    ];
    text = ''
      cd ${repo}

      # Never touch local work: skip if dirty or if local main has
      # unpushed commits. update-status reports the resulting staleness.
      if [ -n "$(git status --porcelain)" ]; then
        echo "checkout is dirty; skipping"
        exit 0
      fi
      # User units can't order after network-online.target (a system target),
      # and a Persistent catch-up run fires early in boot. Retry for ~5 min.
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

      out=$(nix build .#homeConfigurations.odin.activationPackage --no-link --print-out-paths)
      export HOME_MANAGER_BACKUP_EXT="hm-bak"
      "$out/activate"
    '';
  };

  updateStatus = pkgs.writeShellApplication {
    name = "update-status";
    runtimeInputs = with pkgs; [
      coreutils
      systemd
    ];
    text = ''
      # nixos-version is e.g. 26.11.20261122.619c39f; field 3 is the nixpkgs date.
      d=$(cut -d. -f3 /run/current-system/nixos-version)
      age=$(( ( $(date +%s) - $(date -d "$d" +%s) ) / 86400 ))
      if [ "$age" -gt ${toString maxAgeDays} ]; then
        ${notify} --urgency=critical "odin is out of date" \
          "The system's nixpkgs is $age days old. Check: systemctl status nixos-upgrade; journalctl --user -u home-upgrade"
      fi

      if systemctl is-failed --quiet nixos-upgrade.service; then
        ${notify} --urgency=critical "System upgrade failed" "journalctl -u nixos-upgrade -b"
      fi
      if systemctl is-failed --quiet flatpak-update.service; then
        ${notify} --urgency=critical "Flatpak update failed" "journalctl -u flatpak-update -b"
      fi
      if systemctl --user is-failed --quiet home-upgrade.service; then
        ${notify} --urgency=critical "Home Manager upgrade failed" "journalctl --user -u home-upgrade"
      fi

      booted=$(readlink /run/booted-system/kernel /run/booted-system/kernel-modules)
      current=$(readlink /run/current-system/kernel /run/current-system/kernel-modules)
      if [ "$booted" != "$current" ]; then
        ${notify} "Reboot to finish updates" "A new kernel or driver is installed."
      fi
    '';
  };
in
{
  system.autoUpgrade = {
    enable = true;
    flake = "github:hamishmorgan/.dotfiles#odin";
    upgrade = false; # use the flake.lock that CI already verified
    operation = "switch"; # userland updates live; kernel waits for a reboot
    dates = "05:00";
    randomizedDelaySec = "15min";
    persistent = true;
  };

  # All Flatpaks here are system installs from Flathub, so this runs as root.
  systemd = {
    services.flatpak-update = {
      description = "Update system Flatpaks";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      path = [ pkgs.flatpak ];
      script = ''
        flatpak update --system --noninteractive --assumeyes
        flatpak uninstall --system --unused --noninteractive --assumeyes
      '';
      serviceConfig.Type = "oneshot";
    };
    timers.flatpak-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "05:15";
        RandomizedDelaySec = "15min";
        Persistent = true;
      };
    };

    user = {
      services.home-upgrade = {
        description = "Pull dotfiles and activate Home Manager";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe homeUpgrade;
        };
      };
      timers.home-upgrade = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "05:30";
          RandomizedDelaySec = "15min";
          Persistent = true;
        };
      };

      services.update-status = {
        description = "Warn about stale or failed updates and pending reboots";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe updateStatus;
        };
      };
      timers.update-status = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnStartupSec = "3min"; # after login, once the shell is up
          OnCalendar = "daily";
          Persistent = true;
        };
      };
    };
  };
}
