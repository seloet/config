{ pkgs, lib, hexVulkanDevice ? null }:

pkgs.stdenv.mkDerivation (finalAttrs: {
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
      --set ALSA_PLUGIN_DIR ${pkgs.pipewire}/lib/alsa-lib${
        lib.optionalString (
          hexVulkanDevice != null
        ) " --set GGML_VK_VISIBLE_DEVICES ${lib.escapeShellArg hexVulkanDevice}"
      }
  '';

  meta = {
    description = "Hex local voice dictation";
    homepage = "https://github.com/anomalyco/hex";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hex";
    platforms = [ "x86_64-linux" ];
  };
})
