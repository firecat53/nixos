{
  pkgs,
  ...
}:
{
  # General systemwide packages
  environment.systemPackages = with pkgs; [
    bottom
    curl
    dua
    fd
    git
    jq
    # So TERM=xterm-kitty works over ssh; ncurses ships no entry for it
    kitty.terminfo
    lf
    nix-tree
    pciutils
    python3
    ripgrep
    rsync
    screen
    tmux
    wget
    wireguard-tools
    usbutils
    # `restic mount` execs fuse2's `fusermount`; fuse3 only ships fusermount3,
    # which takes the same CLI. Drop once restic/restic#22000 is in nixpkgs
    # (NixOS/nixpkgs#582550).
    (runCommand "fusermount-compat" { } ''
      mkdir -p $out/bin
      ln -s ${fuse3}/bin/fusermount3 $out/bin/fusermount
    '')
  ];
}
