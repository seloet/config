{ pkgs, ... }:

let
  jupyterPython = pkgs.python3.withPackages (
    ps: with ps; [
      ipykernel
      jupyter-core
      jupyter-client
      nbformat
      jupytext
      pytest
    ]
  );

  # Expose only notebook/test CLIs so this environment does not shadow the
  # system python3 derivation from modules/profiles/workstation.nix.
  jupyterTools = pkgs.runCommand "emacs-jupyter-tools" { } ''
    mkdir -p "$out/bin"
    for bin in jupyter jupyter-kernelspec jupytext pytest; do
      ln -s "${jupyterPython}/bin/$bin" "$out/bin/$bin"
    done
  '';

  rWithLsp = pkgs.rWrapper.override {
    packages = with pkgs.rPackages; [ languageserver ];
  };
in
{
  # Doom manages its own theme (doom-tokyo-night) and font configuration;
  # Stylix's Emacs target injects a base16 theme via default.el after init.el.
  stylix.targets.emacs.enable = false;

  programs.emacs = {
    enable = true;
    package = pkgs.emacs-pgtk;
    extraPackages =
      epkgs: with epkgs; [
        vterm
        pdf-tools
        zmq
        treesit-grammars.with-all-grammars
      ];
  };

  home.sessionPath = [ "$HOME/.config/emacs/bin" ];

  home.packages = with pkgs; [
    jupyterTools
    pyright
    ruff

    marksman
    markdownlint-cli2
    prettier
    pandoc
    harper

    texlab
    texliveSmall
    ghostscript

    rWithLsp
    quarto

    nerd-fonts.symbols-only
    symbola
  ];

  xdg.dataFile."jupyter/kernels/nix-python3/kernel.json".text = builtins.toJSON {
    argv = [
      "${jupyterPython}/bin/python3"
      "-m"
      "ipykernel_launcher"
      "-f"
      "{connection_file}"
    ];
    display_name = "Python 3 (Nix)";
    language = "python";
  };

  xdg.configFile."doom" = {
    source = ./doom;
    recursive = true;
    force = true;
  };
}
