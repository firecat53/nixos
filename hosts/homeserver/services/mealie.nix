# Mealie - recipe manager and meal planner
{
  config,
  ...
}:
{
  sops.secrets.mealie-env = { }; # OIDC_CLIENT_SECRET=...

  services.mealie = {
    enable = true;
    listenAddress = "127.0.0.1";
    database.createLocally = true;
    settings = {
      BASE_URL = "https://recipes.firecat53.me";
      OIDC_AUTH_ENABLED = "true";
      OIDC_CONFIGURATION_URL = "https://auth.firecat53.me/.well-known/openid-configuration";
      OIDC_CLIENT_ID = "mealie";
      OIDC_PROVIDER_NAME = "Authelia";
      OIDC_AUTO_REDIRECT = "true";
      TOKEN_TIME = "720"; # hours (default 48); keeps the phone PWA logged in for 30 days
    };
    credentialsFile = config.sops.secrets.mealie-env.path;
  };

  # Traefik routers/service generated from the registry (recipes entry) by lan-proxy.nix.
}
