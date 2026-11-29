### Stirling-PDF https://github.com/Stirling-Tools/Stirling-PDF
{ pkgs, ... }:
{
  services.stirling-pdf = {
    enable = true;
    # MIT-only build; no built-in login, access is LAN-proxy only
    package = pkgs.stirling-pdf-free;
    environment = {
      SERVER_PORT = 8880;
    };
  };
  # Traefik routers/service generated from the registry (pdf entry) by lan-proxy.nix.
}
