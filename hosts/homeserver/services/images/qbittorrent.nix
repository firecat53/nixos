# qbittorrent-nox, running in the wireguard pod's network namespace.
{
  pkgs,
  uid,
  gid,
}:
let
  inherit (pkgs) lib;

  # 5.3.0 is banned by a tracker. Hold at 5.2.2 once nixpkgs moves past it;
  # until then this is just the nixpkgs package (no rebuild).
  qbittorrent-nox =
    if lib.versionOlder pkgs.qbittorrent-nox.version "5.3.0" then
      pkgs.qbittorrent-nox
    else
      # 5.2.2 doesn't build against libtorrent 2.1
      (pkgs.qbittorrent-nox.override { libtorrent-rasterbar = pkgs.libtorrent-rasterbar-2_0_x; })
      .overrideAttrs
        (_: rec {
          version = "5.2.2";
          src = pkgs.fetchFromGitHub {
            owner = "qbittorrent";
            repo = "qBittorrent";
            tag = "release-${version}";
            hash = "sha256-5lGv1ajuDE/DTqUbnVeRRBcXntrzn6bs72mZbQMf7Fc=";
          };
        });

  # Seed config for a fresh /config volume; qbittorrent owns the file after that.
  # Pinning the session to wireguard0 is what keeps traffic off a leaked default
  # route.
  defaultConfig = pkgs.writeText "qBittorrent.conf" ''
    [BitTorrent]
    Session\Interface=wireguard0
    Session\InterfaceName=wireguard0

    [LegalNotice]
    Accepted=true

    [Preferences]
    WebUI\ReverseProxySupportEnabled=true
    WebUI\ServerDomains=*
  '';

  entrypoint = pkgs.writeShellScriptBin "qbittorrent" ''
    set -e
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.python3 # search plugins
        qbittorrent-nox
      ]
    }

    CONF="$HOME/qBittorrent/qBittorrent.conf"
    umask 002

    if [ ! -f "$CONF" ]; then
        mkdir -p "$HOME/qBittorrent"
        cp ${defaultConfig} "$CONF"
        chmod 644 "$CONF" # store files are read-only
    fi

    exec qbittorrent-nox
  '';
in
pkgs.dockerTools.streamLayeredImage {
  name = "qbittorrent";
  contents = [
    entrypoint
    pkgs.bashInteractive # for `podman exec`
    pkgs.coreutils
    # Tracker announces are mostly https; without these every one of them fails
    # certificate verification.
    pkgs.dockerTools.caCertificates
    qbittorrent-nox
  ];
  extraCommands = ''
    mkdir -p bin config data etc
    ln -sf ${pkgs.bashInteractive}/bin/bash bin/sh

    cat > etc/passwd <<EOF
    root:x:0:0:root:/root:/bin/sh
    qbittorrent:x:${toString uid}:${toString gid}::/config:/bin/sh
    EOF
    cat > etc/group <<EOF
    root:x:0:
    users:x:${toString gid}:
    EOF
  '';
  # Matches the uid:gid the container runs as, so a fresh volume comes up
  # owned correctly.
  fakeRootCommands = ''
    chown -R ${toString uid}:${toString gid} config data
  '';
  config = {
    Cmd = [ "${entrypoint}/bin/qbittorrent" ];
    Env = [
      "HOME=/config"
      "XDG_CONFIG_HOME=/config"
      "XDG_DATA_HOME=/config"
      "SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt"
      "SSL_CERT_DIR=/etc/ssl/certs"
    ];
    WorkingDir = "/config";
    Volumes = {
      "/config" = { };
      "/data" = { };
    };
  };
}
