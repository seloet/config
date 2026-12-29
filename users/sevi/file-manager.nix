{ config, pkgs, ... }:

let
  editor = builtins.baseNameOf config.home.sessionVariables.EDITOR;
in
{
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    shellWrapperName = "yy";
    plugins.mount = pkgs.yaziPlugins.mount;
    extraPackages = [
      pkgs.glib.bin
      pkgs.udisks
      pkgs.util-linux.bin
    ];
    keymap.mgr.prepend_keymap = [
      {
        on = "M";
        run = "plugin mount";
        desc = "Mount or unmount drives";
      }
    ];
    settings = {
      manager.show_hidden = true;
      opener.zathura = [
        {
          run = "zathura %s";
          desc = "Zathura";
          for = "linux";
          orphan = true;
        }
      ];
      opener.glow = [
        {
          run = "glow --tui %s1";
          desc = "Glow";
          for = "linux";
          block = true;
        }
      ];
      opener.${editor} = [
        {
          run = "${editor} %s";
          desc = if editor == "nvim" then "Neovim" else "Micro";
          for = "linux";
          block = true;
        }
      ];
      open.prepend_rules = [
        {
          url = "*.ipynb";
          use = editor;
        }
        {
          url = "*.md";
          use = "glow";
        }
        {
          mime = "application/pdf";
          use = "zathura";
        }
        {
          mime = "text/markdown";
          use = "glow";
        }
        {
          mime = "text/plain";
          use = editor;
        }
        {
          url = "*.nix";
          use = editor;
        }
      ];
    };
  };

  xdg.desktopEntries.glow = {
    name = "Glow";
    genericName = "Markdown Viewer";
    comment = "Render Markdown in a terminal";
    exec = "${pkgs.ghostty}/bin/ghostty -o background-opacity=1 -e ${pkgs.glow}/bin/glow --tui %f";
    terminal = false;
    type = "Application";
    mimeType = [ "text/markdown" ];
    categories = [ "Utility" ];
  };

  xdg.configFile."fsel/config.toml".text = ''
    terminal_launcher = "ghostty -e"
  '';

  xdg.mimeApps = {
    enable = true;
    defaultApplications."application/pdf" = [
      "org.pwmt.zathura-pdf-mupdf.desktop"
    ];
    defaultApplications."text/markdown" = [
      "glow.desktop"
    ];
    defaultApplications."text/plain" = [
      "${editor}.desktop"
    ];
  };
}
