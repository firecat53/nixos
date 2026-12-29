{
  inputs,
  pkgs,
  ...
}:
let
  my-python-packages =
    ps: with ps; [
      ansible
      ansible-core
      grip
      ipython
      ipdb
      pip
      podman
      python-lsp-ruff
    ];
in
{
  home.packages = with pkgs; [
    # Terminal tools
    age
    android-tools
    atool
    autossh
    bottom
    distrobox
    dua
    eternal-terminal
    fd
    file
    mosh
    p7zip
    ripgrep
    sops
    stow
    udiskie
    unzip
    # Terminal applications
    andcli
    bitwarden-cli
    exiftool
    hcloud
    home-manager
    jellyfin-tui
    # Tests recompile most of the dependencies, doubling the build time
    (inputs.matui.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
      doCheck = false;
    })
    mediainfo
    rendercv
    pkgs.unstable.spotatui
    sshfs
    inputs.tabview.packages.${pkgs.stdenv.hostPlatform.system}.default
    todoman
    w3m
    # Development tools
    ctags
    highlight
    (python3.withPackages my-python-packages)
    ruff
    tig
    # Gui applications
    inputs.bwm.packages.${pkgs.stdenv.hostPlatform.system}.default
    dmenu
    electrum
    firefox
    fluffychat
    hunspell
    hunspellDicts.en-us-large
    imv
    keepassxc
    inputs.keepmenu.packages.${pkgs.stdenv.hostPlatform.system}.default
    libreoffice
    pinentry-qt
    resources
    ripdrag
    rustdesk-flutter
    scrcpy
    simple-scan
    spotify
    inputs.todocalmenu.packages.${pkgs.stdenv.hostPlatform.system}.default
    ungoogled-chromium
    inputs.urlscan.packages.${pkgs.stdenv.hostPlatform.system}.default
    wl-clipboard
    zathura
    zoom-us
  ];
}
