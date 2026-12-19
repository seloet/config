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

  # Copy Tern-0.9.44-linux-x86_64.tar.gz from your other desktop, import it with:
  #   nix-store --add-fixed sha256 ~/Downloads/Tern-0.9.44-linux-x86_64.tar.gz
  # then remove this line to enable Tern here too.
  profiles.desktop.enableTern = false;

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

  system.stateVersion = "26.05";
}
