# Aurral - music discovery, downloads and Subsonic streaming
{
  config,
  pkgs,
  ...
}:
{
  sops.secrets.aurral-env = { }; # OIDC_CLIENT_SECRET=...

  services.aurral = {
    enable = true;
    # Stable's 3.2.0 isn't cached and its clock-sensitive tests fail locally;
    # unstable's identical version is cached.
    package = pkgs.unstable.aurral;
    # Runs as firecat53:users so downloads land group-shared like the rest of
    # /mnt/downloads.
    user = "firecat53";
    group = "users";
    # Library folder is picked in the first-run wizard rather than via
    # LIBRARY_FOLDER: the module's tmpfiles rule for that path would reset its
    # mode to 0770 and drop the setgid bit.
    directories = [ "/mnt/downloads/music" ];
    environment = {
      AURRAL_PUBLIC_URL = "https://music.firecat53.me";
      OIDC_ENABLED = "true";
      OIDC_ISSUER = "https://auth.firecat53.me";
      OIDC_CLIENT_ID = "aurral";
      OIDC_ADMIN_USERS = "firecat53"; # role is reset from this at every SSO login
      OIDC_REDIRECT_URI = "https://music.firecat53.me/sso/callback";
    };
    environmentFile = config.sops.secrets.aurral-env.path;
  };

  systemd.services.aurral = {
    unitConfig.RequiresMountsFor = [
      "/mnt/downloads/music"
      "/mnt/media/music"
    ];
    # Existing library: add it in Aurral as a read-only folder.
    serviceConfig.BindReadOnlyPaths = [ "/mnt/media/music" ];
  };

  # Traefik routers/service generated from the registry (music entry) by lan-proxy.nix.
}
