{
  osConfig,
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
  llama = pkgs.llama-cpp.override (
    { cudaSupport = osConfig.profiles.workstation.llmBackend == "cuda"; }
    // lib.optionalAttrs (
      osConfig.profiles.workstation.llmBackend == "cuda"
      && osConfig.profiles.workstation.cudaVersion == "12_9"
    ) {
      cudaPackages = pkgs.cudaPackages_12_9;
    }
  );
  desktopLlama =
    if osConfig.profiles.workstation.llmBackend == "cuda" then
      inputs.self.lib.cudaForArchs osConfig.profiles.workstation.cudaArchitectures llama
    else
      llama;
  llmAgentPkgs = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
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
      (pkgs.callPackage ../../packages/codex.nix { upstreamCodex = llmAgentPkgs.codex; })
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
      (pkgs.callPackage ../../packages/hex-dictation.nix {
        hexVulkanDevice = osConfig.profiles.workstation.hexVulkanDevice;
      })
      smassh
      tuxedo
      libreoffice-qt
      solidcraft
      (pkgs.callPackage ../../packages/spotifast.nix { })
    ]);

  programs.btop.enable = true;
  stylix.targets.btop.enable = true;
}
