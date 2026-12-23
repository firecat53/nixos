{
  inputs,
  pkgs,
  ...
}:
{
  home.packages = [ inputs.mddog.packages.${pkgs.stdenv.hostPlatform.system}.default ];

  xdg.configFile = {
    "mddog/config.toml".text = ''
      theme = "catppuccin-mocha.css"
    '';
    "mddog/catppuccin-mocha.css".source = ./mddog-catppuccin-mocha.css;
  };
}
