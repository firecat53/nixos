# Main configuration
{
  inputs,
  pkgs,
  ...
}:
{
  # adjust according to your platform, such as
  imports = [
    ./disko-config.nix
    ./hardware-configuration.nix
    ./services
    ../modules/common
    ../modules/servers
    ../modules/avahi.nix
    ../modules/boot.nix
    ../modules/libvirt.nix
    ../modules/podman.nix
    ../modules/zfs.nix
    ../../home-manager/home-manager.nix
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.home-manager
    inputs.sops-nix.nixosModules.sops
  ];

  home-manager.users.firecat53 = {
    imports = [
      inputs.sops-nix.homeManagerModule
      ../../home-manager/homeserver.nix
    ];
  };

  tmuxStatusColor = "#89b4fa"; # catppuccin mocha blue

  networking.hostName = "homeserver"; # Define your hostname.
  networking.hostId = "abcd1234";
  networking.firewall.trustedInterfaces = [ "wg0" ];
  networking.useDHCP = false;

  systemd.network = {
    enable = true;
    netdevs = {
      "20-br0" = {
        netdevConfig = {
          Kind = "bridge";
          Name = "br0";
        };
      };
    };
    networks = {
      "30-enp4s0" = {
        matchConfig.Name = "enp4s0";
        networkConfig.Bridge = "br0";
        linkConfig.RequiredForOnline = "enslaved";
      };
      "40-br0" = {
        matchConfig.Name = "br0";
        address = [ "192.168.200.101/24" ];
        gateway = [ "192.168.200.1" ];
        dns = [ "192.168.200.1" ];
        bridgeConfig = { };
        linkConfig = {
          RequiredForOnline = "routable";
        };
      };
      "wg0".address = [ "10.200.200.6/24" ];
    };
  };

  ### apcupsd
  services.apcupsd.enable = true;

  ### Add extra media packages
  users.users.firecat53 = {
    packages = with pkgs; [
      exiftool
      ffmpeg
      gdu
      mediainfo
      par2cmdline
      unrar
    ];
  };

  boot.tmp.useTmpfs = true;

  # datapool is on separate SATA drives (mirrored), not managed by disko
  fileSystems."/mnt/downloads" = {
    device = "datapool/downloads";
    fsType = "zfs";
    options = [ "X-mount.mkdir" ];
  };

  # External USB drive for restic backups
  fileSystems."/mnt/restic" = {
    device = "/dev/disk/by-label/RESTIC";
    fsType = "exfat";
    options = [
      "X-mount.mkdir"
      "nofail"
    ];
  };

  # Unattended: fall back to an older generation if a new one fails to boot
  boot.loader.systemd-boot.bootCounting.enable = true;

  system.stateVersion = "26.11";
}
