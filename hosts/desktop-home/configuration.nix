{ ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./graphics.nix
    ../../modules/profiles/desktop.nix
  ];

  networking.hostName = "desktop-home";

  # Back up existing unmanaged dotfiles on the preserved /home subvolume instead of failing activation.
  home-manager.backupFileExtension = "hm-bak";

  profiles.workstation.monitors = [
    {
      output = "DP-1";
      mode = "1920x1080@239.76";
      position = "0x0";
      scale = 1;
    }
    {
      output = "HDMI-A-1";
      mode = "1920x1080@60.00";
      position = "1920x0";
      scale = 1;
      transform = 3;
    }
  ];

  home-manager.users.sevi.programs.noctalia.settings.location.address = "Leuk";

  system.stateVersion = "26.05";
}
