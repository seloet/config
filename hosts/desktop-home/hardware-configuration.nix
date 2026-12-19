# Hardware configuration for desktop-home (Gigabyte Z490 GAMING X,
# Intel Core i7-10700KF, RTX 2060 + GTX 1050 Ti).
#
# Disk layout (existing LUKS + Btrfs on sda, /home preserved across reinstall):
#   sda: 447G Kingston SA400 SSD
#     ├─ sda1  2G vfat          EFI System Partition -> /boot
#     └─ sda2  445G crypto_LUKS "root"               -> /dev/mapper/root
#        └─ btrfs subvolumes: @ (/), @home (/home), @log (/var/log)
#   sdb1 / sdc1 / sdd1: ext4 storage drives under /mnt/storage*
{ config, lib, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usbhid"
    "usb_storage"
    "sd_mod"
    "sr_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];

  boot.initrd.luks.devices."root" = {
    device = "/dev/disk/by-uuid/0b75c7f8-d5bd-4025-b7a5-1a76c24b3f1f";
    bypassWorkqueues = true;
  };

  fileSystems."/" = {
    device = "/dev/mapper/root";
    fsType = "btrfs";
    options = [
      "subvol=@"
      "compress=zstd"
    ];
  };

  fileSystems."/home" = {
    device = "/dev/mapper/root";
    fsType = "btrfs";
    options = [
      "subvol=@home"
      "compress=zstd"
      "noatime"
    ];
  };

  fileSystems."/var/log" = {
    device = "/dev/mapper/root";
    fsType = "btrfs";
    options = [
      "subvol=@log"
      "compress=zstd"
      "noatime"
    ];
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/18AD-C962";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  fileSystems."/mnt/storage-120gb" = {
    device = "/dev/disk/by-uuid/6d1d90a4-0490-42f7-b592-8ab3fae5eba9";
    fsType = "ext4";
    options = [
      "defaults"
      "noatime"
      "nofail"
      "x-systemd.device-timeout=10s"
    ];
  };

  fileSystems."/mnt/storage-2tb" = {
    device = "/dev/disk/by-uuid/eea48b21-40d4-4acd-aeaa-03e2f08673fc";
    fsType = "ext4";
    options = [
      "defaults"
      "noatime"
      "commit=60"
      "nofail"
      "x-systemd.device-timeout=10s"
    ];
  };

  fileSystems."/mnt/storage" = {
    device = "/dev/disk/by-uuid/efbf29df-e907-411f-9743-fecbed8492e7";
    fsType = "ext4";
    options = [
      "defaults"
      "noatime"
      "commit=60"
      "nofail"
      "x-systemd.device-timeout=10s"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /mnt/storage-120gb 0755 ${config.profiles.workstation.user} ${config.profiles.workstation.user} -"
    "d /mnt/storage-2tb 0755 ${config.profiles.workstation.user} ${config.profiles.workstation.user} -"
    "d /mnt/storage 0755 ${config.profiles.workstation.user} ${config.profiles.workstation.user} -"
  ];

  swapDevices = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
