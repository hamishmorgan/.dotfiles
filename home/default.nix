{
  username,
  homeDirectory,
  ...
}:

{
  home = {
    inherit username homeDirectory;
    stateVersion = "25.11";
    sessionPath = [
      "$HOME/bin"
      "$HOME/.local/bin"
    ];
  };

  home.shellAliases = {
    ".." = "cd ..";
    "..." = "cd ../..";
    "...." = "cd ../../..";
    c = "clear";
  };

  nixpkgs.config.allowUnfree = true;

  xdg.enable = true;

  programs.home-manager.enable = true;

  # Expire generations older than 30 days (monthly). Without this they pile
  # up as GC roots and the system's nix.gc can't reclaim their store paths.
  services.home-manager.autoExpire.enable = true;

  # Determinate Nix warns while Home Manager generates its options manpage
  # (upstream #7935). Use the online manual instead.
  manual.manpages.enable = false;

  imports = [
    ./agents
    ./auto-upgrade.nix
    ./bat.nix
    ./bun.nix
    ./delta.nix
    ./direnv.nix
    ./eza.nix
    ./fd.nix
    ./fzf.nix
    ./gh.nix
    ./git
    ./jq.nix
    ./mise.nix
    ./niri
    ./npm.nix
    ./ripgrep.nix
    ./rust.nix
    ./shells
    ./ssh.nix
    ./system
    ./terminals
    ./vscode.nix
    ./zed.nix
    ./zoxide.nix
  ];
}
