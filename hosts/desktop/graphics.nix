{ config, lib, ... }:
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
}
