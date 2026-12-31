# Seerr (formerly Jellyseerr) - media request manager
{
  pkgs,
  ...
}:
{
  services.seerr = {
    enable = true;
    package = pkgs.unstable.seerr;
  };
  # Jellyfin/Radarr/Sonarr connections aren't module options - they live in
  # $configDir/settings.json, written by the app's first-run setup wizard.

  # Traefik routers/service generated from the registry (seerr entry) by lan-proxy.nix.
}
