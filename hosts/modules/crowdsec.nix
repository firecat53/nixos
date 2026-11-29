# CrowdSec for internet-facing hosts: parses sshd + Traefik access logs, pulls
# the community blocklist, and bans offenders in iptables (before the TLS
# handshake reaches Traefik). Private/wireguard ranges are whitelisted, so the
# VPS -> homeserver proxy hop can't get banned; so are the hosts' public IPs
# (the tunnel endpoints) and a few app-client false positives.
{
  config,
  ...
}:
let
  traefikLog = "/var/log/traefik/access.log";
in
{
  services.crowdsec = {
    enable = true;
    autoUpdateService = true;
    hub = {
      collections = [
        "crowdsecurity/linux"
        "crowdsecurity/traefik"
        "crowdsecurity/http-cve"
      ];
      parsers = [ "crowdsecurity/whitelists" ];
    };
    # Group-readable Traefik access log
    extraGroups = [ "traefik" ];
    settings = {
      parsers.s02Enrich = [
        {
          name = "firecat53/whitelists";
          description = "Our own hosts and known app-client false positives";
          whitelist = {
            reason = "own hosts / app clients";
            # Home and VPS public IPs: a ban on either drops the wireguard tunnel
            ip = [
              "50.46.34.102"
              "5.78.80.98"
            ];
            expression = [
              # Finamp fetches hundreds of /Items/<id> at once -> http-crawl-non_statics
              "evt.Meta.target_fqdn == 'jellyfin.firecat53.me' && evt.Meta.http_status matches '^[23]'"
              # Audiobookshelf 404s for every author without a photo -> http-probing
              "evt.Meta.target_fqdn == 'books.firecat53.me' && evt.Meta.http_status == '404' && evt.Meta.http_path matches '^/api/authors/[^/]+/image([?]|$)'"
            ];
          };
        }
      ];
      acquisitions = [
        {
          source = "journalctl";
          journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
          labels.type = "syslog";
        }
        {
          filenames = [ traefikLog ];
          labels.type = "traefik";
        }
      ];
      # Per-IP scenarios miss scrapers that rotate through hundreds of IPs in
      # one provider (e.g. Tencent, ~1200 IPs/min). Count distinct IPs per ASN
      # and ban the offending IP's announced range instead. Fediverse servers
      # are excluded so a boosted post's link-preview stampede doesn't trip it.
      scenarios = [
        {
          type = "leaky";
          name = "firecat53/http-asn-distributed-crawl";
          description = "Many distinct IPs from one ASN hitting HTTP";
          filter = ''
            evt.Meta.log_type == 'http_access-log'
            && evt.Meta.ASNNumber not in ["", "0"]
            && not (evt.Meta.http_user_agent matches '(?i)(mastodon|akkoma|pleroma|misskey|sharkey|gotosocial|friendica|lemmy|pixelfed|peertube|synapse)')
          '';
          groupby = "evt.Meta.ASNNumber";
          distinct = "evt.Meta.source_ip";
          capacity = 50;
          leakspeed = "10s";
          blackhole = "1m";
          scope = {
            type = "Range";
            expression = "evt.Meta.SourceRange";
          };
          labels = {
            service = "http";
            behavior = "http:crawl";
            label = "Distributed crawl from one ASN";
            remediation = true;
          };
        }
      ];
      config = {
        # Pre-26.11 module's data dir: keeps the DB, hub and both API registrations
        config_paths.data_dir = "/var/lib/crowdsec/state";
        api.server = {
          listen_uri = "127.0.0.1:8095"; # 8080 is taken on both hosts
          online_client.credentials_path = "/var/lib/crowdsec/state/online_api_credentials.yaml";
        };
      };
    };
  };

  services.crowdsec-firewall-bouncer.enable = true;

  # JSON access log for crowdsec, readable via the traefik group
  services.traefik.staticConfigOptions.accessLog = {
    filePath = traefikLog;
    format = "json";
    # Headers are dropped by default; the traefik parser wants User-Agent
    fields.headers.names.User-Agent = "keep";
  };
  systemd.services.traefik.serviceConfig = {
    LogsDirectory = "traefik";
    LogsDirectoryMode = "0750";
  };

  services.logrotate.settings.traefik-access = {
    files = traefikLog;
    frequency = "daily";
    rotate = 7;
    copytruncate = true;
  };
}
