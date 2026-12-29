{ ... }:

{
  imports = [
    ./common.nix
    ./apps.nix
    ./gdrive.nix
    ./calendar.nix
    ./editor.nix
    ./emacs.nix
    ./noctalia.nix
    ./hyprland.nix
    ./wallpaper.nix
    ./cliphist.nix
  ];

  home.file.".local/bin/keep-awake" = {
    source = ./scripts/keep-awake;
    executable = true;
    force = true;
  };
}
