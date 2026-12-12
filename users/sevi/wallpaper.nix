{ config, lib, ... }:

let
  directory = "${config.home.homeDirectory}/Pictures/Wallpapers";
in
{
  home.activation.createWallpaperDirectory = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p ${lib.escapeShellArg directory}
  '';

  # Noctalia owns the live palette; Stylix still themes the other applications.
  stylix.targets.noctalia.enable = false;
  programs.noctalia.settings = {
    wallpaper = {
      inherit directory;
      default.path = "color:#1a1b26";
      transition = [ "fade" ];
      transition_duration = 200;
    };
    theme = {
      mode = "dark";
      source = "builtin";
      builtin = "Tokyo-Night";
    };
  };
}
