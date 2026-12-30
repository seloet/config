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
    # Keep Hex's speech model off the primary RTX 2060; Vulkan index 1 is the GTX 1050 Ti.
    hexVulkanDevice = "1";
  };

  # Persistent, colon-free DRM card symlinks. Aquamarine splits AQ_DRM_DEVICES on ':', so
  # /dev/dri/by-path/pci-0000:... cannot be used, and cardN numbering is not stable.
  # Match only primary DRM nodes (cardN): not renderD* nodes, nor cardN-<connector> entries.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNEL!="card*-*", SUBSYSTEMS=="pci", KERNELS=="0000:01:00.0", SYMLINK+="dri/rtx2060"
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNEL!="card*-*", SUBSYSTEMS=="pci", KERNELS=="0000:03:00.0", SYMLINK+="dri/gtx1050ti"
  '';

  home-manager.users.${config.profiles.workstation.user} = {
    programs.btop.settings.shown_boxes = "cpu mem net proc gpu0 gpu1";

    # RTX 2060 (01:00.0) is the primary compositor GPU; the GTX 1050 Ti (03:00.0) is listed
    # second so monitors on either card work. Both remain visible to CUDA/Vulkan.
    wayland.windowManager.hyprland.extraConfig = lib.mkAfter ''
      hl.env("AQ_DRM_DEVICES", "/dev/dri/rtx2060:/dev/dri/gtx1050ti")
    '';
  };
}
