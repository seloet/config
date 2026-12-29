{ pkgs, lib, upstreamCodex }:

pkgs.runCommand "codex-${upstreamCodex.version}-packaged" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
  mkdir -p "$out/libexec/codex/"{bin,codex-path,codex-resources} "$out/bin"
  cp -a ${upstreamCodex}/libexec/codex/bin/. "$out/libexec/codex/bin/"
  install -m 755 ${pkgs.ripgrep}/bin/rg "$out/libexec/codex/codex-path/rg"
  install -m 755 ${pkgs.bubblewrap}/bin/bwrap "$out/libexec/codex/codex-resources/bwrap"
  cp ${upstreamCodex}/libexec/codex/codex-package.json "$out/libexec/codex/"

  makeWrapper "$out/libexec/codex/bin/codex" "$out/bin/codex" \
    --prefix PATH : ${lib.makeBinPath [ pkgs.bubblewrap ]}
  ln -s ../libexec/codex/bin/codex-code-mode-host "$out/bin/codex-code-mode-host"
  ln -s ../libexec/codex/bin/logs_client "$out/bin/logs_client"
  ln -s ${upstreamCodex}/share "$out/share"
''
