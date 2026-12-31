# Main configuration
{
  inputs,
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
    ../modules/boot.nix
    ../modules/zfs.nix
    inputs.disko.nixosModules.disko
    inputs.sops-nix.nixosModules.sops
  ];

  tmuxStatusColor = "#a6e3a1"; # catppuccin mocha green

  networking.hostName = "backup"; # Define your hostname.
  networking.hostId = "fedd1234";
  networking.useDHCP = false;
  networking.firewall.trustedInterfaces = [ "wg0" ];
  systemd.network = {
    enable = true;
    networks."10-lan" = {
      matchConfig.Name = "eno1";
      networkConfig.DHCP = "yes";
      linkConfig.RequiredForOnline = "routable";
    };
    networks."wg0".address = [ "10.200.200.4/24" ];
  };

  # Swap (zram)
  zramSwap.enable = true;

  boot.zfs.extraPools = [ "backuppool" ];
  boot.tmp.useTmpfs = true;

  # Unattended: fall back to an older generation if a new one fails to boot
  boot.loader.systemd-boot.bootCounting.enable = true;

  system.stateVersion = "26.11";
}
