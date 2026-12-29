{ config, lib, ... }:

{
  # Bound writeback bursts on the 5400 RPM ext4 root disk.
  boot.kernel.sysctl = {
    "vm.dirty_background_bytes" = lib.mkForce 33554432;
    "vm.dirty_bytes" = lib.mkForce 134217728;
  };
  fileSystems."/".options = [ "commit=60" ];
  fileSystems."/mnt/nvme" = {
    device = "/dev/disk/by-uuid/8bd698f5-e8bc-49f8-bc0c-061fe0d3672f";
    fsType = "ext4";
    options = [
      "noatime"
      "nofail"
      "x-systemd.device-timeout=10s"
    ];
  };

  fileSystems."/mnt/hdd-sdc3" = {
    device = "/dev/disk/by-uuid/09b61b57-f7b5-47c3-8fe3-e3949660a7ed";
    fsType = "ext4";
    options = [
      "defaults"
      "noatime"
      "commit=60"
      "nofail"
      "x-systemd.automount"
      "x-systemd.idle-timeout=300"
      "x-systemd.device-timeout=10s"
    ];
  };

  # Crucial C400 256 GiB MLC SSD (ata-C400-MTFDDAK256MAM_000000001250035A30D0):
  # UUIDs reserved for hosts/desktop/prepare-ssd-sdd1.sh (16 GiB swap + ~222 GiB ext4).
  swapDevices = [
    {
      device = "/dev/disk/by-uuid/7f3c9a2e-4b18-4d6f-9c12-8a5e3b0d4c11";
      priority = 10;
      discardPolicy = "once";
      options = [ "nofail" ];
    }
  ];

  fileSystems."/mnt/ssd-sdd1" = {
    device = "/dev/disk/by-uuid/4a8d6f12-9e3c-4b7a-8150-2d9f6c3e7b24";
    fsType = "ext4";
    options = [
      "defaults"
      "noatime"
      "nofail"
      "x-systemd.automount"
      "x-systemd.device-timeout=10s"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /mnt/nvme 0755 ${config.profiles.workstation.user} ${config.profiles.workstation.user} -"
    "d /mnt/hdd-sdc3 0755 ${config.profiles.workstation.user} users -"
    "d /mnt/ssd-sdd1 0755 ${config.profiles.workstation.user} ${config.profiles.workstation.user} -"
  ];
}
