{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  androidBuildTools = builtins.head (pkgs.androidenv.composeAndroidPackages {
    buildToolsVersions = [ "35.0.0" ];
  }).build-tools;
  zipalign = pkgs.runCommand "android-zipalign" { } ''
    mkdir -p "$out/bin"
    ln -s ${androidBuildTools}/libexec/android-sdk/build-tools/35.0.0/zipalign "$out/bin/zipalign"
  '';
  anki = pkgs.anki.overrideAttrs (old: {
    env = old.env // {
      # Anki's offline wheel list omits orjson's meteorjson dependency.
      UV_FIND_LINKS = pkgs.symlinkJoin {
        name = "anki-uv-wheels";
        paths = [
          old.env.UV_FIND_LINKS
          pkgs.anki.python.pkgs.meteorjson.dist
        ];
      };
    };
  });
  binwalk = pkgs.binwalk.override {
    # Keep the distribution name for Python's metadata check, not the CLI name.
    uefi-firmware-parser = pkgs.python3Packages.toPythonApplication pkgs.python3Packages.uefi-firmware;
  };
  llama = pkgs.llama-cpp.override { cudaSupport = config.workstation.llmBackend == "cuda"; };
  desktopLlama =
    if config.workstation.llmBackend == "cuda" then
      inputs.self.lib.desktopCuda llama
    else
      llama;
  llmAgentPkgs = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  upstreamCodex = llmAgentPkgs.codex;
  codex = pkgs.runCommand "codex-${upstreamCodex.version}-packaged" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    mkdir -p "$out/libexec/codex/"{bin,codex-path,codex-resources} "$out/bin"
    cp -a ${upstreamCodex}/libexec/codex/bin/. "$out/libexec/codex/bin/"
    install -m 755 ${pkgs.ripgrep}/bin/rg "$out/libexec/codex/codex-path/rg"
    install -m 755 ${pkgs.bubblewrap}/bin/bwrap "$out/libexec/codex/codex-resources/bwrap"
    cp ${upstreamCodex}/libexec/codex/codex-package.json "$out/libexec/codex/"

    makeWrapper "$out/libexec/codex/bin/codex" "$out/bin/codex" \
      --prefix PATH : ${lib.makeBinPath [ pkgs.bubblewrap ]}
    ln -s ../libexec/codex/bin/codex-code-mode-host "$out/bin/codex-code-mode-host"
    ln -s ../libexec/codex/bin/logs_client "$out/bin/logs_client"
    ln -s ${upstreamCodex}/share "$out/share"
  '';
  hexDictation = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "hex-dictation";
    version = "3.9.0";
    src = pkgs.fetchurl {
      url = "https://github.com/anomalyco/hex/releases/download/v${finalAttrs.version}/hex-${finalAttrs.version}-linux-x64.deb";
      hash = "sha256-IkU8SNN1Uj5WwVEbjeN8MahiPAf5pWh1zGAFsl2VVi8=";
    };

    nativeBuildInputs = with pkgs; [ autoPatchelfHook makeWrapper ];
    buildInputs = with pkgs; [ stdenv.cc.cc.lib alsa-lib libxkbcommon openssl vulkan-loader ];
    # Hex loads the display, GPU and audio backends at runtime.
    runtimeDependencies = with pkgs; map lib.getLib [
      fontconfig
      libva
      libx11
      libxcb
      libxcursor
      libxi
      pipewire
      wayland
    ];

    unpackPhase = ''
      ar p "$src" data.tar.gz | tar -xz
    '';
    installPhase = ''
      mkdir -p "$out"
      mv usr/bin usr/share "$out/"
      mv usr/lib/systemd "$out/share/"
      substituteInPlace "$out/share/applications/anomaly.hex.desktop" \
        "$out/share/systemd/user/hex.service" --replace-fail /usr/bin/hex "$out/bin/hex"
    '';
    postFixup = ''
      wrapProgram "$out/bin/hex" \
        --prefix PATH : ${lib.makeBinPath (with pkgs; [ curl ffmpeg-headless wl-clipboard wtype ])} \
        --set ALSA_PLUGIN_DIR ${pkgs.pipewire}/lib/alsa-lib
    '';

    meta = {
      description = "Hex local voice dictation";
      homepage = "https://github.com/anomalyco/hex";
      license = lib.licenses.mit;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      mainProgram = "hex";
      platforms = [ "x86_64-linux" ];
    };
  });
  spotifast = pkgs.appimageTools.wrapType2 (finalAttrs: {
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
  });
in
{
  home.file.".local/share/rea/android/jadx-headless-mcp-0.7.1-all.jar".source = pkgs.fetchurl {
    url = "https://github.com/1013503897/jadx-headless-mcp/releases/download/v0.7.1/jadx-headless-mcp-0.7.1-all.jar";
    sha256 = "6e5eacf500b64292bfb73c49797c1958f6ee44646e43e868039ae7feb573ff75";
  };

  home.packages =
    (with pkgs; [
      anki
      zed-editor
      glow
      chafa
      sc-im
      fsel
      fastfetch
      fd
      ripgrep
      jq
      gh
      # Android application inspection and REA's optional local backends.
      jadx
      apktool
      apksigner
      zipalign
      jdk21
      ghidra-bin
      rizin
      gdb
      wireshark-cli
      binwalk
      unblob
      codex
      inputs.autolith.packages.${pkgs.stdenv.hostPlatform.system}.default
      llmAgentPkgs.antigravity-cli
      rclone
      desktopLlama
      python3Packages.huggingface-hub
      keepassxc
      yt-dlp
      qbittorrent
      vlc
      wineWow64Packages.stable
      cliamp
      kaggle
      llmAgentPkgs.omp
      bk
      thunderbird-bin
      protonmail-bridge-gui
      grim
      slurp
      wl-clipboard
      hexDictation
      smassh
      tuxedo
      libreoffice-qt
      solidcraft
      spotifast
    ]);

  programs.btop.enable = true;
  stylix.targets.btop.enable = true;
}
