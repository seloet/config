{ pkgs, ... }:

let
  tern = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "tern";
    version = "0.9.44";

    src =
      let
        archive = "Tern-${finalAttrs.version}-linux-x86_64.tar.gz";
      in
      pkgs.requireFile {
        name = archive;
        hash = "sha256-4cxeL33med8l0cQVXZxkFBKBw6egJwjQ+5zBh8noKEc=";
        message = ''
          Download ${archive} from Stencil and import it with:
            nix-store --add-fixed sha256 ~/Downloads/${archive}
        '';
      };

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    preferLocalBuild = true;
    allowSubstitutes = false;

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
      license = pkgs.lib.licenses.unfree;
      sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
      mainProgram = "tern";
      platforms = [ "x86_64-linux" ];
    };
  });
in

{
  imports = [
    ./hardware-configuration.nix
    ./performance.nix
    ./graphics.nix
    ./storage.nix
    ../../modules/profiles/workstation.nix
  ];

  networking.hostName = "desktop";
  services.tailscale.enable = true;
  programs.steam.enable = true;

  # Keep the manually imported archive across garbage collections.
  system.extraDependencies = [ tern.src ];

  environment.systemPackages = [
    (pkgs.callPackage ./strata.nix { })
    pkgs.lutris
    pkgs.umu-launcher
    pkgs.winetricks
    tern
  ];

  home-manager.users.sevi.home.file.".local/share/Steam/compatibilitytools.d/${pkgs.proton-ge-bin.version}-x86_64".source =
    pkgs.proton-ge-bin.steamcompattool;

  seloet.bootChoreography.gpuDriver = "nvidia";
  seloet.memory = {
    swapfilePath = null;
  };

  profiles.workstation = {
    enable = true;
    user = "sevi";
    keyboard = "us";
    localAssistant = false;
    nasMount = true;
    portableWidgets = false;
    automaticSuspend = false;
    llmBackend = "cuda";
    monitors = [
      {
        output = "HDMI-A-2";
        mode = "3440x1440@49.99";
        position = "0x0";
        # Closest clean scale to the portrait monitor's physical text size.
        scale = 1.25;
      }
      {
        output = "HDMI-A-1";
        mode = "1920x1080@74.97";
        position = "-1080x0";
        scale = 1;
        transform = 1;
      }
    ];
  };

  system.stateVersion = "26.05";
  console.keyMap = "us";
}
