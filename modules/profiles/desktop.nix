{ config, lib, pkgs, ... }:

let
  cfg = config.profiles.workstation;
  monitors = cfg.monitors;
  primaryMonitor = (builtins.head monitors).output;
  workspaceRules = lib.concatImapStringsSep "\n" (
    idx: monitor:
    ''      hl.workspace_rule({ workspace = "${toString idx}", monitor = ${builtins.toJSON monitor.output}, default = true, persistent = true })''
  ) monitors;
in
{
  imports = [
    ./workstation.nix
    ./desktop/performance.nix
  ];

  config = {
    programs.steam = {
      enable = true;
      extraCompatPackages = [ pkgs.proton-ge-bin ];
    };

    # Allow the local session to control external monitor backlights over DDC/CI.
    hardware.i2c.enable = true;

    environment.systemPackages = [
      (pkgs.callPackage ../../packages/tern.nix { })
      pkgs.lutris
      pkgs.umu-launcher
      pkgs.winetricks
      pkgs.ddcutil
    ] ++ lib.optional (cfg.llmBackend == "cuda") (pkgs.callPackage ../../packages/strata.nix {
      cudaArchitectures = cfg.cudaArchitectures;
    });

    hardware.graphics.extraPackages = [ pkgs.nvidia-vaapi-driver ];

    services.xserver.videoDrivers = [ "nvidia" ];
    hardware.nvidia = {
      modesetting.enable = true;
      open = lib.mkDefault true;
      nvidiaPersistenced = true;
    };

    # boot-choreography loads nvidia in initrd before stage-2 softdeps can pull nvidia-uvm.
    boot.kernelModules = [ "nvidia_uvm" ];

    seloet.bootChoreography.gpuDriver = "nvidia";

    profiles.workstation = {
      enable = lib.mkDefault true;
      user = lib.mkDefault "sevi";
      keyboard = lib.mkDefault "us";
      nasMount = lib.mkDefault true;
      llmBackend = lib.mkDefault "cuda";
    };

    console.keyMap = lib.mkOverride 900 "us";

    home-manager.users.${cfg.user} = {
      programs.btop = lib.mkIf (cfg.llmBackend == "cuda") {
        # Add the driver library path so btop can load NVIDIA's NVML library.
        package = pkgs.btop.override { cudaSupport = true; };
        settings.shown_boxes = lib.mkDefault "cpu mem net proc gpu0";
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
