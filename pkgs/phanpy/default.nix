# Phanpy: static Mastodon/Akkoma web client, packaged from the prebuilt release.
{
  stdenvNoCC,
  fetchzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "phanpy";
  version = "2026.11.30.d173716";
  src = fetchzip {
    url = "https://github.com/cheeaun/phanpy/releases/download/${finalAttrs.version}/phanpy-dist.tar.gz";
    hash = "sha256-qwPXLFyvoYPJByjyuo8o3Y/P0Hpd1BxNk7GzliaX5/4=";
    stripRoot = false;
  };
  installPhase = ''
    cp -r . $out
  '';
})
