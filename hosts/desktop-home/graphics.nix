{ config, lib, ... }:

{
  # Dual GPU: RTX 2060 (Turing TU104, sm_75, displays) + GTX 1050 Ti (Pascal GP107, sm_61).
  # Pascal requires the proprietary kernel module (open = false), the 580 LTSB branch
  # (CUDA 13.0 max), and CUDA 12.9 builds targeting both sm_61 and sm_75.
  hardware.nvidia = {
    open = false;
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    nvidiaSettings = true;
  };

  boot.extraModprobeConfig = lib.mkAfter ''
    options nvidia NVreg_EnablePCIERelaxedOrderingMode=1
  '';

  profiles.workstation = {
    cudaArchitectures = "61;75";
    cudaVersion = "12_9";
  };

  home-manager.users.${config.profiles.workstation.user} = {
    programs.btop.settings.shown_boxes = "cpu mem net proc gpu0 gpu1";

    # Pin Aquamarine/Hyprland to the RTX 2060 (01:00.0) where the displays are attached.
    wayland.windowManager.hyprland.extraConfig = lib.mkAfter ''
      hl.env("AQ_DRM_DEVICES", "/dev/dri/by-path/pci-0000:01:00.0-card")
    '';
  };
}
