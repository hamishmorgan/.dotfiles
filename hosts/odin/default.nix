{
  self,
  nixpkgs,
  noctalia,
}:

nixpkgs.lib.nixosSystem {
  system = "x86_64-linux";
  specialArgs = {
    inherit nixpkgs noctalia;
  };
  modules = [
    ./configuration.nix
    { system.configurationRevision = self.rev or self.dirtyRev or "dirty"; }
  ];
}
