# Public reverse-proxy routers for *.firecat53.me.
#
# Homeserver-hosted services are reached over the wireguard mesh by proxying
# to the homeserver's *existing* Traefik (10.200.200.6) using its .lan name as
# the backend with passHostHeader=false, so its current routers match unchanged
# and serve the correct cert. The .lan names resolve to the homeserver via the
# networking.hosts entries below. TLS for *.firecat53.me terminates here.
{
  lib,
  ...
}:
let
  # Service registry is the single source of truth (shared with the
  # homeserver's lan-proxy.nix — see ../../modules/service-registry.nix).
  # Authelia and gatus derive their views from the same file.
  inherit (import ../../modules/service-registry.nix) hsIP homeserver vps;

  mw = auth: [ "headers" ] ++ lib.optional auth "authelia";

  # Prefix generated router/service names with "me-" to avoid clashing with the
  # existing *.firecat53.com routers (e.g. grafana) on this host.
  renamed = fn: set: lib.mapAttrs' (name: s: lib.nameValuePair "me-${name}" (fn name s)) set;

  mkRemoteRouter = name: s: {
    rule = "Host(`${name}.firecat53.me`)";
    service = "me-${name}";
    entrypoints = [ "websecure" ];
    middlewares = mw s.auth;
  };
  mkRemoteService = _: s: {
    loadBalancer = {
      # Default false: send the .lan name as Host so the homeserver's existing
      # routers match. Opt into passHost = true for apps that build absolute
      # URLs/redirects from the Host header (e.g. gollum) — they need the real
      # *.firecat53.me host plus a matching homeserver router. See service-registry.nix.
      passHostHeader = s.passHost or false;
      serversTransport = "wg-homeserver";
      servers = [ { url = "https://${s.lan}"; } ];
    };
  };
  mkLocalRouter = name: s: {
    rule = "Host(`${name}.firecat53.me`)";
    service = "me-${name}";
    entrypoints = [ "websecure" ];
    middlewares = mw s.auth;
  };
  mkLocalService = _: s: {
    loadBalancer.servers = [ { url = "http://localhost:${toString s.port}"; } ];
  };
in
{
  # Resolve homeserver .lan names across the wireguard tunnel.
  networking.hosts."${hsIP}" = map (s: s.lan) (lib.attrValues homeserver);

  # Forgejo SSH: TCP passthrough to the homeserver's built-in SSH server
  # (forgejo SSH_LISTEN_PORT = 3022). Must be reachable on the wg interface.
  services.traefik.dynamicConfigOptions.tcp = {
    routers.forgejo-ssh = {
      rule = "HostSNI(`*`)";
      entrypoints = [ "tcp-2222" ];
      service = "forgejo-ssh";
    };
    services.forgejo-ssh.loadBalancer.servers = [ { address = "${hsIP}:3022"; } ];
  };

  services.traefik.dynamicConfigOptions.http = {
    serversTransports = {
      # Skip backend cert verification only for the wireguard leg to the
      # homeserver's Traefik. The link itself is authenticated/encrypted by
      # wireguard; this just tolerates cert/SNI mismatches on the .lan names
      # (e.g. the homeserver's self-signed default cert before ACME issuance).
      wg-homeserver = {
        insecureSkipVerify = true;
        # Ping idle HTTP/2 conns so ones black-holed by a router restart are
        # dropped in seconds instead of hanging requests until TCP gives up
        forwardingTimeouts = {
          readIdleTimeout = "30s";
          pingTimeout = "15s";
        };
      };
    };
    routers =
      (renamed mkRemoteRouter homeserver)
      // (renamed mkLocalRouter vps)
      // {
        # Authelia login portal (no forward-auth on itself)
        auth = {
          rule = "Host(`auth.firecat53.me`)";
          service = "authelia";
          entrypoints = [ "websecure" ];
        };
        auth-com = {
          rule = "Host(`auth.firecat53.com`)";
          service = "authelia";
          entrypoints = [ "websecure" ];
        };
      };
    services =
      (renamed mkRemoteService homeserver)
      // (renamed mkLocalService vps)
      // {
        authelia.loadBalancer.servers = [ { url = "http://127.0.0.1:9091"; } ];
      };
    middlewares = {
      authelia.forwardAuth = {
        address = "http://127.0.0.1:9091/api/authz/forward-auth";
        trustForwardHeader = true;
        authResponseHeaders = [
          "Remote-User"
          "Remote-Groups"
          "Remote-Name"
          "Remote-Email"
        ];
      };
    };
  };
}
