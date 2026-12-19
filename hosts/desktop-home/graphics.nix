{ config, ... }:

{
  # Dual GPU: RTX 2060 (Turing TU104) + GTX 1050 Ti (Pascal GP107).
  # Pascal requires the proprietary kernel module (open = false) and the 580 LTSB branch.
  hardware.nvidia = {
    open = false;
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    nvidiaSettings = true;
  };
}
