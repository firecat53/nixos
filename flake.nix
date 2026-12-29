{
  description = "System configurations";

  inputs = {
    nixpkgs-unstable.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    catppuccin.url = "github:catppuccin/nix/release-26.11";

    # Upstream targets nixos-unstable (needs go_1_26)
    chroncal.url = "github:DouglasdeMoura/chroncal";
    chroncal.inputs.nixpkgs.follows = "nixpkgs-unstable";

    # No nixpkgs follows: a slow build that would rerun on nixpkgs bumps
    matui.url = "github:pkulak/matui";

    mddog.url = "github:qu8n/mddog";
    mddog.inputs.nixpkgs.follows = "nixpkgs";

    # Personal project flakes and secrets

    # Dashboard web assets; not a flake (its nix/ dir is the Pi kiosk image)
    bfd-apparatus.url = "git+https://git.firecat53.me/firecat53/BFD-apparatus.git";
    bfd-apparatus.flake = false;

    bwm.url = "github:firecat53/bitwarden-menu";
    bwm.inputs.nixpkgs.follows = "nixpkgs";

    crewsense.url = "git+https://git.firecat53.me/firecat53/crewsense.git";
    crewsense.inputs.nixpkgs.follows = "nixpkgs";

    keepmenu.url = "github:firecat53/keepmenu";
    keepmenu.inputs.nixpkgs.follows = "nixpkgs";

    memories.url = "git+https://git.firecat53.me/firecat53/memories.git";
    memories.inputs.nixpkgs.follows = "nixpkgs";

    tabview.url = "github:firecat53/tabview";
    tabview.inputs.nixpkgs.follows = "nixpkgs";

    todocalmenu.url = "git+https://git.firecat53.me/firecat53/todocalmenu";
    todocalmenu.inputs.nixpkgs.follows = "nixpkgs";

    urlscan.url = "github:firecat53/urlscan";
    urlscan.inputs.nixpkgs.follows = "nixpkgs";

    # Private repo; ssh alias and deploy key in common/sshd.nix.
    my-secrets.url = "git+ssh://forgejo/firecat53/nixos-secrets";
    my-secrets.flake = false;

    neovim.url = "git+https://git.firecat53.me/firecat53/nix-neovim.git";
    neovim.inputs.nixpkgs.follows = "nixpkgs-unstable";
  };

  outputs =
    inputs@{
      self,
      catppuccin,
      disko,
      home-manager,
      nixpkgs,
      nixpkgs-unstable,
      sops-nix,
      ...
    }:
    let
      inherit (self) outputs;
      # Helper function to create a nixos system configuration
      # Usage:
      #   Default x86_64:  mkSystem { host = "hostname"; };
      #   Custom system:   mkSystem { host = "hostname"; system = "aarch64-linux"; };
      #   Other file:      mkSystem { host = "hostname"; file = "desktop.nix"; };
      mkSystem =
        {
          host,
          file ? "configuration.nix",
          system ? "x86_64-linux",
        }:
        nixpkgs.lib.nixosSystem {
          modules = [
            { nixpkgs.hostPlatform = system; }
            ./hosts/${host}/${file}
          ];
          specialArgs = {
            inherit inputs outputs;
          };
        };
    in
    {
      nixosConfigurations = {
        backup = mkSystem { host = "backup"; };
        # Throwaway installs for testing hardware or VMs
        generic-desktop = mkSystem {
          host = "generic";
          file = "desktop.nix";
        };
        generic-server = mkSystem { host = "generic"; };
        homeserver = mkSystem { host = "homeserver"; };
        installer = mkSystem { host = "installer/iso"; };
        laptop = mkSystem { host = "laptop"; };
        # Stage-1 install target; regenerate its hardware-configuration.nix first.
        minimal = mkSystem { host = "installer/minimal"; };
        office = mkSystem { host = "office"; };
        vps = mkSystem { host = "vps"; };
      };

      # Rescue/installer ISO; built monthly on the homeserver.
      packages.x86_64-linux.installer-iso =
        self.nixosConfigurations.installer.config.system.build.isoImage;

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;
    };
}
