{ lib, ... }:

{
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    completionInit = "autoload -U compinit && compinit -C";
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
  };

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.gh.enable = true;
  # Keep gh's settings writable while Home Manager configures the Git helper.
  xdg.configFile."gh/config.yml".enable = false;

  programs.git = {
    enable = true;
    lfs.enable = true;
    includes = [
      { path = "~/.config/git/private"; }
    ];
    settings = {
      user.name = "severin";
      user.email = "232327182+seloet@users.noreply.github.com";
      init.defaultBranch = "main";
    };
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
  };

  programs.ghostty = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      "confirm-close-surface" = false;
      "background-opacity" = 0.85;
      "copy-on-select" = true;
      "keybind" = "ctrl+shift+insert=paste_from_selection";
    };
  };

  programs.foot = {
    enable = true;
    settings.colors-dark.alpha = lib.mkForce 0.85;
  };

  programs.tmux = {
    enable = true;
    keyMode = "vi";
    terminal = "tmux-256color";
    extraConfig = ''
      bind h select-pane -L
      bind j select-pane -D
      bind k select-pane -U
      bind l select-pane -R
    '';
  };
}
