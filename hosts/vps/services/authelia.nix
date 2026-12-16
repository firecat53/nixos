# Authelia - SSO for protected *.firecat53.me / *.firecat53.com resources
#
# Required secrets (add to vps/secrets.yaml in the nixos-secrets repo):
#   authelia-jwt              - random string (JWT signing)
#   authelia-session          - random string (session cookie signing)
#   authelia-storage          - random string (sqlite encryption key)
#   authelia-users            - users_database.yml (argon2 hashes + TOTP)
#   authelia-oidc-hmac        - random string (OIDC HMAC secret)
#   authelia-oidc-jwks-key    - RSA private key PEM (OIDC token signing)
#
# Generate users file with:  authelia crypto hash generate argon2
#
# OIDC provider. Generate the secrets with:
#   authelia-oidc-hmac:      authelia crypto rand --length 64 --charset rfc3986
#   authelia-oidc-jwks-key:  authelia crypto pair rsa generate    (use private.pem)
# Per-client secret + hash (plaintext goes into the app, hash goes in client
# config below):
#   nix run nixpkgs#authelia crypto hash generate pbkdf2 --variant sha512 --random --random.length 72 --random.charset rfc3986
{
  config,
  lib,
  ...
}:
let
  # Forward-auth protected resources are derived from the service registry
  # (auth = true), so this list can never drift from proxy-me.nix.
  reg = import ../../modules/service-registry.nix;
  allServices = reg.homeserver // reg.vps;
  protected = lib.filterAttrs (_: s: s.auth) allServices;
  protectedDomains = map (n: "${n}.firecat53.me") (lib.attrNames protected);

  # Protected hosts that aren't registry entries: the VPS's Traefik dashboard
  # lives on firecat53.com with a hand-written router.
  extraProtectedDomains = [
    "monitor.firecat53.com"
  ];

  # Per-service access_control overrides (e.g. microbin's public paste viewing)
  # are declared as a `rules` list on the service's service-registry.nix entry, so they
  # live and die with that entry. The `domain` is derived from the attr name.
  bypassRules = lib.concatLists (
    lib.mapAttrsToList (
      n: s: map (r: r // { domain = "${n}.firecat53.me"; }) (s.rules or [ ])
    ) allServices
  );
in
{
  config = {
    sops.secrets = {
      authelia-jwt.owner = "authelia-main";
      authelia-session.owner = "authelia-main";
      authelia-storage.owner = "authelia-main";
      authelia-users.owner = "authelia-main";
      authelia-oidc-hmac.owner = "authelia-main";
      authelia-oidc-jwks-key.owner = "authelia-main";
    };

    services.redis.servers.authelia = {
      enable = true;
      port = 0;
      unixSocket = "/run/redis-authelia/redis.sock";
      unixSocketPerm = 660;
    };
    users.users.authelia-main.extraGroups = [ "redis-authelia" ];
    systemd.services.authelia-main = {
      after = [ "redis-authelia.service" ];
      wants = [ "redis-authelia.service" ];
    };

    services.authelia.instances.main = {
      enable = true;
      secrets = {
        jwtSecretFile = config.sops.secrets.authelia-jwt.path;
        sessionSecretFile = config.sops.secrets.authelia-session.path;
        storageEncryptionKeyFile = config.sops.secrets.authelia-storage.path;
        oidcHmacSecretFile = config.sops.secrets.authelia-oidc-hmac.path;
        oidcIssuerPrivateKeyFile = config.sops.secrets.authelia-oidc-jwks-key.path;
      };
      settings = {
        theme = "dark";
        server.address = "tcp://127.0.0.1:9091";
        # Only authenticate the forward-auth endpoint via the session cookie.
        # The default strategies also include HeaderAuthorization, which makes
        # Authelia consume the `Authorization` header — that breaks downstream
        # services that use their own HTTP Basic auth (gollum, today, transmission,
        # syncthing): the browser's `Authorization: Basic <service-creds>` gets
        # validated against Authelia (and fails) instead of passing through to the
        # homeserver Traefik basicAuth. Dropping HeaderAuthorization lets it pass.
        server.endpoints.authz.forward-auth = {
          implementation = "ForwardAuth";
          authn_strategies = [
            { name = "CookieSession"; }
          ];
        };
        log.level = "info";
        totp.issuer = "firecat53.me";

        authentication_backend.file = {
          path = config.sops.secrets.authelia-users.path;
          password.algorithm = "argon2";
        };

        # The default in-memory store drops every session on restart, forcing re-login.
        session.redis = {
          host = "/run/redis-authelia/redis.sock";
          port = 0;
        };

        session.cookies = [
          {
            domain = "firecat53.me";
            authelia_url = "https://auth.firecat53.me";
            default_redirection_url = "https://firecat53.me";
          }
          {
            domain = "firecat53.com";
            authelia_url = "https://auth.firecat53.com";
            default_redirection_url = "https://firecat53.com";
          }
        ];

        storage.local.path = "/var/lib/authelia-main/db.sqlite3";
        notifier.filesystem.filename = "/var/lib/authelia-main/notification.txt";

        # OIDC client configurations. All clients are self-hosted apps, so
        # consent_mode = "implicit" skips the consent screen (default "auto"
        # means explicit consent on every authorization). LubeLogger in
        # particular re-runs the flow daily (hardcoded 1-day OIDC cookie).
        identity_providers.oidc.clients = [
          # Immich
          {
            client_id = "immich";
            client_name = "immich";
            client_secret = "$pbkdf2-sha512$310000$xhCohOhUKduv1okrZ0FAng$jNLWkEu2Mw/ntWsOJTaMawu7n9Vy.VBUY.IMNcg7uxlx0/RbNw9AiOlDFVM5TAi8PrIAx58myEoNlIkcRAGrmQ"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = false;
            pkce_challenge_method = "";
            redirect_uris = [
              "https://pics.firecat53.me/auth/login"
              "https://pics.firecat53.me/user-settings"
              "https://pics.firecat53.me/api/oauth/mobile-redirect"
              "app.immich:///oauth-callback"
              # To allow auth from *.lan.firecat53.net
              "https://pics.lan.firecat53.net/auth/login"
              "https://pics.lan.firecat53.net/user-settings"
            ];
            scopes = [
              "openid"
              "profile"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_post";
          }
          # audiobookshelf
          {
            client_id = "audiobookshelf";
            client_name = "audiobookshelf";
            client_secret = "$pbkdf2-sha512$310000$nQGmwUlTUkoYdgTKUGgvtA$XBz433wudd0m3CBizBZ57Oc6laTWLGCZsEYjXxCywvsi8vmpOXk6y/IqjD7CKEWgEjgM.CkxmuRH4o7vX/Kiow"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = true;
            pkce_challenge_method = "S256";
            redirect_uris = [
              "https://books.firecat53.me/audiobookshelf/auth/openid/callback"
              "https://books.firecat53.me/audiobookshelf/auth/openid/mobile-redirect"
              "audiobookshelf://oauth"
              # To allow auth from *.lan.firecat53.net
              "https://books.lan.firecat53.net/audiobookshelf/auth/openid/callback"
              "https://books.lan.firecat53.net/audiobookshelf/auth/openid/mobile-redirect"
            ];
            scopes = [
              "openid"
              "profile"
              "groups"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_basic";
          }
          # LubeLogger
          {
            client_id = "lubelogger";
            client_name = "LubeLogger";
            client_secret = "$pbkdf2-sha512$310000$G8hOOzVyFP2Sbt6kTryaRQ$RX9SXgQmIdGtpH6iVUiXs6R1d9oBiiOc.Xq0Iot05WYG3wWNdXtlcbGdJ91Mr9pQ1coEsloL7IuC5qxZ/wZZzg"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = false;
            pkce_challenge_method = "";
            redirect_uris = [
              "https://cars.firecat53.me/Login/RemoteAuth"
            ];
            scopes = [
              "openid"
              "profile"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_post";
          }
          # Miniflux
          {
            client_id = "miniflux";
            client_name = "Miniflux";
            client_secret = "$pbkdf2-sha512$310000$adwMtGDrSWrSEfVR61IbKw$2uS8YrQ.6WKmFv6bi9qLAdF/e/m7bNdHZ0CvvzdmOnHSCphVcqtXk5TUC2.2mk2Fdy1YLAcrJF3fbcA28hbl7Q"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = false;
            pkce_challenge_method = "";
            redirect_uris = [
              "https://rss.firecat53.me/oauth2/oidc/callback"
            ];
            scopes = [
              "openid"
              "profile"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_basic";
          }
          # Mealie
          {
            client_id = "mealie";
            client_name = "Mealie";
            client_secret = "$pbkdf2-sha512$310000$sIH0gZU0T1BzVhUOqcCrGQ$OvIwNQ81SCBMo6hL6/iw63efswaJLeb0rHLGzHD9n9SdWl1Ong/lvcexjt1auGpAsA/Kw.iLLxpk5BQtWVjdyA"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = true;
            pkce_challenge_method = "S256";
            redirect_uris = [
              "https://recipes.firecat53.me/login"
            ];
            scopes = [
              "openid"
              "profile"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_basic";
          }
          # Aurral
          {
            client_id = "aurral";
            client_name = "Aurral";
            client_secret = "$pbkdf2-sha512$310000$95/AXmfcf.//7BtyA.pWSQ$BuxXrWv9dump46ECe4shwpzsi55sL7Y9klcyycQBVyaCSrAaxbsyCMfJmOnsB9IFPcMxT81yLu6VJAIQpuradw"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = false;
            pkce_challenge_method = "";
            redirect_uris = [
              "https://music.firecat53.me/sso/callback"
            ];
            scopes = [
              "openid"
              "profile"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_basic";
          }
          # Grafana
          {
            client_id = "grafana";
            client_name = "Grafana";
            client_secret = "$pbkdf2-sha512$310000$eo9SYAQLcLdyqft5Q3Bzkg$JcqHU9Mt8.R.TVzfWdJOSXkpGxDKKIXEWNP0DhNj1MvpriaPQ1FNblLdi0/DsovA299SHco8Jfg7Pdm67XGBmg"; # digest only
            public = false;
            authorization_policy = "two_factor";
            consent_mode = "implicit";
            require_pkce = true;
            pkce_challenge_method = "S256";
            redirect_uris = [
              "https://grafana.firecat53.com/login/generic_oauth"
            ];
            scopes = [
              "openid"
              "profile"
              "groups"
              "email"
            ];
            response_types = [ "code" ];
            grant_types = [ "authorization_code" ];
            access_token_signed_response_alg = "none";
            userinfo_signed_response_alg = "none";
            token_endpoint_auth_method = "client_secret_post";
          }
        ];

        access_control = {
          default_policy = "deny";
          # Per-service bypass/override rules (e.g. microbin's public paste
          # viewing) are declared on each service's service-registry.nix entry and
          # collected into `bypassRules` above, so they live and die with that
          # entry. Rules are evaluated top-down, first match wins; bypass rules
          # come before the blanket two_factor rule below.
          rules = bypassRules ++ [
            # Protected resources: require 2FA from the internet.
            # Derived from service-registry.nix `auth = true` entries.
            {
              domain = protectedDomains ++ extraProtectedDomains;
              policy = "two_factor";
            }
          ];
        };
      };
    };
  };
}
