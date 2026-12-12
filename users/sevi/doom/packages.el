;;; $DOOMDIR/packages.el -*- lexical-binding: t; no-byte-compile: t; -*-

;; Prefer Nix-prebuilt native modules from `programs.emacs.extraPackages` so
;; Straight does not shadow compiled .so / epdfinfo binaries.
(package! vterm :built-in 'prefer)
(package! pdf-tools :built-in 'prefer)
(package! zmq :built-in 'prefer)

;; Transparent .ipynb editing via jupytext with cell navigation & execution
;; (Doom's recommended replacement for deprecated `:tools ein`).
(package! code-cells)
