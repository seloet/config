{ ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./graphics.nix
    ./storage.nix
    ../../modules/profiles/desktop.nix
  ];

  networking.hostName = "desktop";

  boot.extraModprobeConfig = ''
    options iwlmvm power_scheme=1
  '';

  profiles.workstation.monitors = [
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

  system.stateVersion = "26.05";
}
