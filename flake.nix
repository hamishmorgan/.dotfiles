{
  description = "Hamish's dotfiles (Home Manager) and system config (NixOS)";

  inputs = {
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # odin (NixOS + its Home Manager) tracks nixos-unstable: it only advances
    # after the NixOS tests (boot, systemd, display managers) pass. Other
    # profiles stay on nixpkgs-unstable, which also waits for macOS builds.
    # Each machine still uses exactly one nixpkgs, so GTK etc. never mix.
    nixos-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  outputs =
    {
      self,
      nixpkgs-unstable,
      nixos-unstable,
      home-manager,
      ...
    }:
    let
      supportedSystems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
      forAllSystems = nixpkgs-unstable.lib.genAttrs supportedSystems;

      mkHome =
        {
          system,
          username,
          userEmail,
          dotfilesRelPath ? ".dotfiles",
          enableNiri ? false,
          enableOllama ? false,
          isShopify ? false,
          nixpkgs ? nixpkgs-unstable,
        }:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (pkgs.stdenv.hostPlatform) isDarwin;
          homeDirectory = if isDarwin then "/Users/${username}" else "/home/${username}";
        in
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = {
            inherit
              username
              isDarwin
              userEmail
              homeDirectory
              enableNiri
              enableOllama
              isShopify
              ;
            dotfilesPath = "${homeDirectory}/${dotfilesRelPath}";
          };
          modules = [
            ./lib/merge-json.nix
            ./home
          ];
        };
    in
    {
      # Usage: home-manager switch --flake .#shopify
      homeConfigurations = {
        "shopify" = mkHome {
          system = "aarch64-darwin";
          username = "hamish";
          userEmail = "hamish.morgan@shopify.com";
          isShopify = true;
        };
        "personal" = mkHome {
          system = "x86_64-linux";
          username = "hamish";
          userEmail = "hamish.morgan@gmail.com";
        };
        "odin" = mkHome {
          system = "x86_64-linux";
          username = "hamish";
          userEmail = "hamish.morgan@gmail.com";
          dotfilesRelPath = "git/github.com/hamishmorgan/.dotfiles";
          enableNiri = true;
          nixpkgs = nixos-unstable; # must match nixosConfigurations.odin
        };
        "loki" = mkHome {
          system = "x86_64-linux";
          username = "hamish";
          userEmail = "hamish.morgan@gmail.com";
        };
      };

      # nix develop
      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs-unstable.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            shellHook = ''
              git config --local core.hooksPath .githooks
            '';
            packages = with pkgs; [
              # Linting
              shellcheck
              shfmt
              fish # fish --no-execute + fish_indent
              markdownlint-cli2
              yamllint
              stylua
              taplo

              # Testing
              bats

              # Security
              gitleaks

              # Utilities
              bun
              python3

              # Nix linting + formatting
              deadnix
              statix
              nixfmt
            ];
          };
        }
      );

      # NixOS system configurations
      nixosConfigurations.odin = import ./hosts/odin {
        inherit self;
        nixpkgs = nixos-unstable; # must match homeConfigurations.odin
      };

      # Allow `nix fmt`
      formatter = forAllSystems (system: nixpkgs-unstable.legacyPackages.${system}.nixfmt);
    };
}
