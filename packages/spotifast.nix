{ pkgs, lib }:

pkgs.appimageTools.wrapType2 (finalAttrs: {
  pname = "spotifast";
  version = "0.17.1";
  src = pkgs.fetchurl {
    url = "https://github.com/crmne/spotifast/releases/download/v${finalAttrs.version}/spotifast-${finalAttrs.version}-x86_64.AppImage";
    hash = "sha256-OeGODay0cJVz0oUTv4R6udJrSqNgyqyAP+ubhs/9wGI=";
  };

  extraPkgs = pkgs: with pkgs; [
    libxkbcommon
    wayland
    libGL
    libx11
    libxcursor
    libxi
    libxrandr
  ];

  extraInstallCommands = ''
    install -Dm644 ${finalAttrs.contents}/spotifast.desktop "$out/share/applications/spotifast.desktop"
    install -Dm644 ${finalAttrs.contents}/spotifast.svg "$out/share/icons/hicolor/scalable/apps/spotifast.svg"
    substituteInPlace "$out/share/applications/spotifast.desktop" \
      --replace-fail 'Exec=spotifast' "Exec=$out/bin/spotifast"
  '';

  meta = {
    description = "Fast native Spotify client with local playback and Spotify Connect";
    homepage = "https://spotifast.rocks";
    changelog = "https://github.com/crmne/spotifast/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "spotifast";
  };
})
