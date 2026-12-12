{ config, lib, user, ... }:

{
  imports = [
    ./browser.nix
    ./terminal.nix
    ./file-manager.nix
    ./zathura.nix
  ];

  home = {
    username = user;
    homeDirectory = "/home/${user}";
    stateVersion = "23.11";
    pointerCursor.enable = true;
    sessionPath = [ "$HOME/.local/bin" ];
  };

  gtk = {
    enable = true;
    gtk3.extraConfig.gtk-enable-primary-paste = true;
    gtk4.extraConfig.gtk-enable-primary-paste = true;
  };

  dconf.settings."org/gnome/desktop/interface".gtk-enable-primary-paste = true;

  programs.home-manager.enable = true;

  # Rofi is unused; the pinned Stylix target still sets the deprecated font option.
  stylix.targets.rofi.enable = false;
  programs.rofi.settings.font = lib.mkDefault
    "${config.stylix.fonts.monospace.name} ${toString config.stylix.fonts.sizes.popups}";
}
