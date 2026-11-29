# Continuwuity Matrix homeserver (public via the VPS, see vps/services/proxy-net.nix)
{ ... }:
let
  domain = "firecat53.net";
  fqdn = "matrix.${domain}";
  port = 6167; # module default
  router = rule: {
    inherit rule;
    service = "matrix";
    middlewares = [ "headers" ];
    entrypoints = [ "websecure" ];
    tls.certResolver = "le";
  };
in
{
  services.matrix-continuwuity = {
    enable = true;
    settings.global = {
      server_name = domain;
      # Served by continuwuity itself on both hosts (routers below)
      well_known = {
        client = "https://${fqdn}";
        server = "${fqdn}:443";
      };
      url_preview_domain_explicit_allowlist = [ "*" ];
      new_user_displayname_suffix = "🐇";
    };
    # MatrixRTC calls via LiveKit on the VPS (vps/services/livekit.nix)
    settings.global.matrix_rtc.foci = [
      {
        type = "livekit";
        livekit_service_url = "https://livekit.firecat53.com";
      }
    ];
  };

  services.traefik.dynamicConfigOptions.http = {
    routers = {
      matrix = router "Host(`${fqdn}`)";
      matrix-wellknown-root = router "Host(`${domain}`) && PathPrefix(`/.well-known/matrix/`)";
    };
    services.matrix.loadBalancer.servers = [ { url = "http://localhost:${toString port}"; } ];
  };
}
