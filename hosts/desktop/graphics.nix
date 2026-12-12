{ config, lib, pkgs, ... }:
let
  turingUnlock = config.boot.kernelPackages.callPackage ./turing-unlock.nix {
    gpuUnlockFirmware = config.boot.kernelPackages.gpu-unlock.firmware;
  };
in
{
  # Load nlzy/turing-unlock before nvidia in initrd to unlock full-rate FP16 Tensor Cores
  # on the Turing TU102 RTX 2080 Ti (10de:1e07). Use mkAfter so our softdep overrides
  # hardware.nvidia's built-in `softdep nvidia post: nvidia-uvm`.
  boot.extraModulePackages = [ turingUnlock ];
  boot.initrd.kernelModules = lib.mkBefore [ "turing_unlock" ];
  boot.extraModprobeConfig = lib.mkAfter ''
    softdep nvidia pre: turing_unlock post: nvidia-uvm
    options nvidia NVreg_EnablePCIERelaxedOrderingMode=1
  '';
  boot.kernelParams = [ "turing_unlock.targets=0000:01:00.0" ];
  hardware.firmware = [ turingUnlock.firmware ];

  # Allow the local session to control external monitor backlights over DDC/CI.
  hardware.i2c.enable = true;
  environment.systemPackages = [ pkgs.ddcutil ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      nvidia-vaapi-driver
    ];
  };

  # This desktop has a Turing RTX 2080 Ti; both displays use its DRM device.
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    nvidiaPersistenced = true;
  };

  # Unlock the RTX 2080 Ti's 325 W VBIOS power ceiling (default is 260 W).
  systemd.services.nvidia-power-limit = {
    description = "Set RTX 2080 Ti power limit to 325 W";
    wantedBy = [ "multi-user.target" ];
    after = [ "nvidia-persistenced.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${config.hardware.nvidia.package.bin}/bin/nvidia-smi -pl 325";
    };
  };

  home-manager.users.${config.profiles.workstation.user} = {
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
        cursor = { no_hardware_cursors = 0, default_monitor = "HDMI-A-2" },
        debug = { vfr = true },
      })

      -- Hyprland uses workspace placement and startup focus for the main display.
      hl.workspace_rule({ workspace = "1", monitor = "HDMI-A-2", default = true, persistent = true })
      hl.workspace_rule({ workspace = "2", monitor = "HDMI-A-1", default = true, persistent = true })
      hl.on("hyprland.start", function()
        hl.dispatch(hl.dsp.focus({ monitor = "HDMI-A-2" }))
      end)
    '';
  };
}
