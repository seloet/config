{ inputs, lib, ... }:

{
  imports = [
    ./common.nix
    ./apps-surface.nix
    ./gdrive.nix
    ./hyprland-surface.nix
    ./noctalia-surface.nix
    ./wallpaper.nix

    inputs.noctalia.homeModules.default
  ];

  home.sessionVariables = {
    EDITOR = "micro";
    VISUAL = "micro";
  };

  xdg.desktopEntries.screen-keyboard = {
    name = "Toggle Screen Keyboard";
    exec = "pkill -RTMIN -x wvkbd-mobintl";
    terminal = false;
  };

  xdg.mimeApps.defaultApplications = {
    "application/pdf" = lib.mkForce [ "org.gnome.Papers.desktop" ];
    "application/epub+zip" = [ "com.github.johnfactotum.Foliate.desktop" ];
  } // lib.genAttrs [
    "video/mp4"
    "video/x-matroska"
    "video/webm"
    "video/x-msvideo"
    "video/quicktime"
    "video/mpeg"
  ] (_: [ "io.github.celluloid_player.Celluloid.desktop" ]);

  programs.mpv = {
    enable = true;

    config = {
      hwdec = "auto-safe";
      vo = "gpu-next";
      profile = "fast";
      save-position-on-quit = true;
      stop-screensaver = true;
      demuxer-max-bytes = "128MiB";
      sub-font-size = 42;
    };
  };
}
