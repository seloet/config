{ config, lib, pkgs, ... }:

let
  cfg = config.profiles.desktop;
  monitors = config.profiles.workstation.monitors;
  primaryMonitor = (builtins.head monitors).output;
  workspaceRules = lib.concatImapStringsSep "\n" (
    idx: monitor:
    ''      hl.workspace_rule({ workspace = "${toString idx}", monitor = ${builtins.toJSON monitor.output}, default = true, persistent = true })''
  ) monitors;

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
    ./workstation.nix
    ./desktop/performance.nix
  ];

  options.profiles.desktop = {
    enableTern = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install Stencil's Tern terminal from the locally imported release archive.";
    };
  };

  config = {
    services.tailscale.enable = true;
    programs.steam.enable = true;

    # Keep the manually imported archive across garbage collections.
    system.extraDependencies = lib.optional cfg.enableTern tern.src;

    # Allow the local session to control external monitor backlights over DDC/CI.
    hardware.i2c.enable = true;

    environment.systemPackages = [
      (pkgs.callPackage ./desktop/strata.nix { })
      pkgs.lutris
      pkgs.umu-launcher
      pkgs.winetricks
      pkgs.ddcutil
    ] ++ lib.optional cfg.enableTern tern;

    hardware.graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        nvidia-vaapi-driver
      ];
    };

    services.xserver.videoDrivers = [ "nvidia" ];
    hardware.nvidia = {
      modesetting.enable = true;
      open = lib.mkDefault true;
      nvidiaPersistenced = true;
    };

    seloet.bootChoreography.gpuDriver = "nvidia";
    seloet.memory.swapfilePath = null;

    profiles.workstation = {
      enable = lib.mkDefault true;
      user = lib.mkDefault "sevi";
      keyboard = lib.mkDefault "us";
      localAssistant = lib.mkDefault false;
      nasMount = lib.mkDefault true;
      portableWidgets = lib.mkDefault false;
      automaticSuspend = lib.mkDefault false;
      llmBackend = lib.mkDefault "cuda";
    };

    console.keyMap = lib.mkOverride 900 "us";

    home-manager.users.${config.profiles.workstation.user} = {
      home.file.".local/share/Steam/compatibilitytools.d/${pkgs.proton-ge-bin.version}-x86_64".source =
        pkgs.proton-ge-bin.steamcompattool;

      programs.btop = {
        # Add the driver library path so btop can load NVIDIA's NVML library.
        package = pkgs.btop.override { cudaSupport = true; };
        settings.shown_boxes = "cpu mem net proc gpu0";
      };

      wayland.windowManager.hyprland.extraConfig = lib.mkAfter ''
        hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
        hl.env("XDG_SESSION_TYPE", "wayland")
        hl.env("XDG_SESSION_DESKTOP", "Hyprland")
        hl.env("NIXOS_OZONE_WL", "1")
        hl.env("GDK_BACKEND", "wayland,x11,*")
        hl.env("QT_QPA_PLATFORM", "wayland;xcb")
        hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
        hl.env("SDL_VIDEODRIVER", "wayland")
        hl.env("MOZ_ENABLE_WAYLAND", "1")

        hl.env("LIBVA_DRIVER_NAME", "nvidia")
        hl.env("GBM_BACKEND", "nvidia-drm")
        hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
        hl.env("NVD_BACKEND", "direct")
        hl.env("__GL_GSYNC_ALLOWED", "1")
        hl.env("__GL_VRR_ALLOWED", "0")
        hl.env("__GL_SHADER_DISK_CACHE_SIZE", "4294967296")
        hl.env("__GL_SHADER_DISK_CACHE_SKIP_CLEANUP", "1")

        -- Hyprland 0.57 handles explicit sync automatically; its toggles were removed.
        -- Hardware cursors (0) unblock direct_scanout at native scale=1; set to 1 if cursor glitches appear.
        hl.config({
          render = { direct_scanout = 1 },
          cursor = { no_hardware_cursors = 0, default_monitor = ${builtins.toJSON primaryMonitor} },
          debug = { vfr = true },
        })

        -- Hyprland uses workspace placement and startup focus for the main display.
      ${workspaceRules}
        hl.on("hyprland.start", function()
          hl.dispatch(hl.dsp.focus({ monitor = ${builtins.toJSON primaryMonitor} }))
        end)
      '';
    };
  };
}
