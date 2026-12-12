{ pkgs, ... }:

{
  home.packages = with pkgs; [
    micro
    tuxedo
    rclone
    playerctl
    pavucontrol
    libva-utils
    yt-dlp
    qbittorrent
    celluloid
    papers
    foliate
    wvkbd
    iio-hyprland
    brightnessctl
    cliamp
  ];
}
