{ pkgs }:

pkgs.stdenv.mkDerivation (finalAttrs: {
  pname = "tern";
  version = "1.0.7";

  src = pkgs.fetchurl {
    url = "https://build.stencil.so/d/tern/20261229-042324-e66a2e0/Tern-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-t4XbpxiqNQzHwlJhJN1SSoNcj2c1NjuCK/2yW9+jvTI=";
  };

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];
  buildInputs = [ pkgs.stdenv.cc.cc.lib ];

  # These libraries are opened at runtime, not listed in the ELF's dependencies.
  appendRunpaths = [
    (pkgs.lib.makeLibraryPath (with pkgs; [
      libglvnd
      libpulseaudio
      libxcb
      libxkbcommon
      pipewire
      vulkan-loader
      wayland
      webkitgtk_4_1
    ]))
    "/run/opengl-driver/lib"
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 tern "$out/bin/tern"
    install -Dm644 -t "$out/share/doc/tern" LICENSE THIRD-PARTY-NOTICES.txt
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram "$out/bin/tern" --suffix PATH : ${pkgs.lib.makeBinPath (with pkgs; [
      desktop-file-utils
      git
      gtk3
      libsecret
      xdg-utils
    ])}
  '';

  desktopItems = [
    (pkgs.makeDesktopItem {
      name = "so.stencil.tern";
      desktopName = "Tern";
      exec = "tern";
      icon = "utilities-terminal";
      startupWMClass = "so.stencil.tern";
      categories = [ "System" "TerminalEmulator" ];
    })
  ];

  meta = {
    description = "Stencil's native terminal workspace";
    homepage = "https://stencil.so/tern";
    license = pkgs.lib.licenses.mit;
    sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
    mainProgram = "tern";
    platforms = [ "x86_64-linux" ];
  };
})
