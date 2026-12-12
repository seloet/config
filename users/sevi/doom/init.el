;;; $DOOMDIR/init.el -*- lexical-binding: t; -*-

;; Controls which Doom modules are enabled and in what order they load.
;; Run `doom sync` after modifying this file.

(doom! :input

       :completion
       (corfu +orderless)  ; lightweight in-buffer completion with fuzzy matching
       vertico             ; minibuffer fuzzy search (Telescope / Snacks equivalent)

       :ui
       doom                ; doom-themes (doom-tokyo-night)
       dashboard           ; startup splash screen
       hl-todo             ; highlight TODO/FIXME/NOTE/HACK
       modeline            ; doom-modeline
       ophints             ; flash regions acted on by evil operators
       (popup +defaults)   ; tame temporary/REPL/help windows
       (vc-gutter +pretty) ; git diff signs in the fringe
       vi-tilde-fringe     ; vim-style ~ beyond end-of-buffer
       workspaces          ; isolated per-project workspaces

       :editor
       (evil +everywhere)  ; Vim keybindings everywhere
       file-templates      ; auto-snippets for new files
       fold                ; universal code folding
       (format +onsave)    ; Apheleia formatting on save (ruff, prettier, etc.)
       snippets            ; yasnippet templates
       (whitespace +guess +trim)
       word-wrap           ; soft wrapping with language-aware indent

       :emacs
       dired               ; directory browser
       electric            ; smarter electric-indent
       ibuffer             ; interactive buffer list
       tramp               ; remote file editing
       undo                ; persistent undo tree/history
       vc                  ; built-in version control integration

       :term
       vterm               ; fast libvterm terminal (prebuilt via Nix)

       :checkers
       syntax              ; flycheck diagnostics

       :tools
       direnv              ; per-directory nix-direnv environments
       (eval +overlay)     ; inline code evaluation & REPLs
       lookup              ; definitions, references, and docs
       lsp                 ; lsp-mode (supports concurrent add-on servers like harper-ls)
       magit               ; Git porcelain
       pdf                 ; pdf-tools (prebuilt epdfinfo via Nix)
       tree-sitter         ; native treesit grammars (prebuilt via Nix)

       :os
       (:if (featurep :system 'macos) macos)
       tty                 ; terminal Emacs clipboard & mouse integration

       :lang
       emacs-lisp
       (ess +lsp)          ; R, R LSP (languageserver), polymode, poly-R, quarto-mode
       (json +tree-sitter)
       (latex +lsp +cdlatex +fold) ; AUCTeX, texlab, SyncTeX, Zathura/pdf-tools
       (lua +tree-sitter)
       (markdown +lsp)     ; Markdown, marksman, pandoc preview
       (nix +tree-sitter)  ; NixOS flake configuration
       (org +dragndrop     ; ~/notes, Org Journal, Jupyter Babel notebooks, Pandoc, org-modern
            +journal
            +jupyter
            +pandoc
            +pretty)
       (python +lsp +pyright +tree-sitter) ; Python, pyright, ruff, pytest, REPL
       sh
       (yaml +tree-sitter)

       :config
       (default +bindings +smartparens))

;; Avoid flash of white before the Tokyo Night theme loads.
(add-to-list 'initial-frame-alist '(background-color . "#1a1b26"))
