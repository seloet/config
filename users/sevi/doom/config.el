;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; ---------------------------------------------------------------------------
;; Appearance (matching Stylix tokyo-night-dark & FiraCode Nerd Font Mono 11pt)
;; ---------------------------------------------------------------------------

(setq doom-theme 'doom-tokyo-night
      doom-font (font-spec :family "FiraCode Nerd Font Mono" :size 11.0)
      doom-variable-pitch-font (font-spec :family "DejaVu Sans" :size 11.0)
      display-line-numbers-type 'relative)

;; ---------------------------------------------------------------------------
;; Org-mode, ~/notes, & Journaling (mirrors neorg.lua)
;; ---------------------------------------------------------------------------

(setq org-directory "~/notes/"
      org-journal-dir (expand-file-name "journal/" org-directory)
      org-journal-file-format "%Y-%m-%d.org")

(after! org
  (setq org-hide-emphasis-markers t
        org-startup-with-inline-images t
        org-confirm-babel-evaluate
        (lambda (lang _body)
          (not (member lang '("python" "jupyter-python" "R" "jupyter-R")))))

  (add-hook 'org-babel-after-execute-hook #'org-redisplay-inline-images)

  (map! :map org-mode-map
        :n "C-SPC"     #'org-todo
        :n "C-S-M-SPC" (cmd! (org-call-with-arg 'org-todo 'left))
        :n "g O"       #'consult-org-heading))

(after! org-download
  (setq org-download-screenshot-method "grim -g \"$(slurp)\" %s"))

;; ---------------------------------------------------------------------------
;; Python: Ruff formatting/linting & REPL bindings (mirrors notebook.lua)
;; ---------------------------------------------------------------------------

(after! python
  (setq python-check-command "ruff")

  (defun +sevi/python-repl-focus ()
    "Start or focus the inferior Python REPL."
    (interactive)
    (+python/open-repl)
    (pop-to-buffer (python-shell-get-buffer)))

  (defun +sevi/python-repl-send-line ()
    "Send the current line to the inferior Python REPL without changing focus."
    (interactive)
    (unless (python-shell-get-process)
      (save-selected-window (+python/open-repl)))
    (python-shell-send-region (line-beginning-position) (line-end-position)))

  (defun +sevi/python-repl-send-region (beg end)
    "Send the active selection to the inferior Python REPL."
    (interactive "r")
    (unless (python-shell-get-process)
      (save-selected-window (+python/open-repl)))
    (python-shell-send-region beg end))

  (map! :map python-base-mode-map
        :leader
        (:prefix ("r" . "repl")
         :n :desc "Focus Python REPL"       "p" #'+sevi/python-repl-focus
         :n :desc "Send line to REPL"       "l" #'+sevi/python-repl-send-line
         :v :desc "Send selection to REPL"  "s" #'+sevi/python-repl-send-region)))

(after! apheleia
  (setf (alist-get 'python-mode apheleia-mode-alist) '(ruff-isort ruff)
        (alist-get 'python-ts-mode apheleia-mode-alist) '(ruff-isort ruff)))

;; ---------------------------------------------------------------------------
;; Notebooks: Jupyter & .ipynb via jupytext + code-cells (mirrors notebook.lua)
;; ---------------------------------------------------------------------------

(use-package! code-cells
  :commands (code-cells-mode code-cells-mode-maybe code-cells-convert-ipynb)
  :init
  (add-to-list 'auto-mode-alist '("\\.ipynb\\'" . code-cells-convert-ipynb))
  :config
  (defun +sevi/code-cells-eval-region (beg end)
    "Evaluate BEG..END via an associated Jupyter REPL if active, else major-mode REPL."
    (if (bound-and-true-p jupyter-repl-interaction-mode)
        (jupyter-eval-region nil beg end)
      (cond
       ((derived-mode-p 'python-base-mode)
        (unless (python-shell-get-process)
          (save-selected-window (+python/open-repl)))
        (python-shell-send-region beg end))
       ((derived-mode-p 'ess-r-mode)
        (ess-eval-region beg end nil))
       (t (user-error "No notebook evaluator active; run SPC m j to start a Jupyter kernel")))))

  (setq code-cells-eval-region-commands
        '((t . +sevi/code-cells-eval-region)))

  (map! :map code-cells-mode-map
        :n "]c" #'code-cells-forward-cell
        :n "[c" #'code-cells-backward-cell
        :localleader
        :desc "Run notebook cell"     "c" #'code-cells-eval
        :desc "Run cells above"       "b" #'code-cells-eval-above
        :desc "Run all cells"         "a" #'code-cells-eval-whole-buffer
        :desc "Start Jupyter kernel"  "j" #'jupyter-run-repl
        :desc "Link Jupyter kernel"   "l" #'jupyter-repl-associate-buffer))

;; ---------------------------------------------------------------------------
;; Markdown & LaTeX (mirrors editor.nix, notebook.lua, zathura.nix)
;; ---------------------------------------------------------------------------

(after! markdown-mode
  (setq markdown-hide-markup t))

(setq +latex-viewers '(zathura pdf-tools))

;; ---------------------------------------------------------------------------
;; LSP & Harper grammar checker (mirrors writing.lua)
;; ---------------------------------------------------------------------------

(after! lsp-mode
  (setq lsp-auto-guess-root t)

  (dolist (entry '((git-commit-mode . "gitcommit")
                   (markdown-mode . "markdown")
                   (gfm-mode . "markdown")
                   (org-mode . "org")
                   (latex-mode . "latex")
                   (LaTeX-mode . "latex")
                   (tex-mode . "latex")))
    (add-to-list 'lsp-language-id-configuration entry))

  (unless (gethash 'harper-ls lsp-clients)
    (lsp-register-client
     (make-lsp-client
      :new-connection (lsp-stdio-connection '("harper-ls" "--stdio"))
      :activation-fn (lsp-activate-on "gitcommit" "markdown" "org" "latex")
      :server-id 'harper-ls
      :add-on? t))))

(add-hook 'git-commit-mode-hook #'lsp-deferred)
(add-hook 'org-mode-hook #'lsp-deferred)
