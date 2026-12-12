# NixOS configuration

Shared NixOS and Home Manager configuration for `desktop`, `laptop`, and `surface`,
with Hyprland and Stylix. Hosts extend `baseSystem` in `flake.nix`; hardware
settings live in `hosts/<host>/`. `installer` is a separate minimal ISO.

## Validate and deploy

New files must be tracked by Git before a Git-backed flake can evaluate them.

```sh
nix flake check --no-build
nixos-rebuild dry-build --flake .#desktop
sudo nixos-rebuild boot --flake .#desktop
```

Use the configuration matching the target machine (`desktop`, `laptop`, or
`surface`), then reboot. Evaluation and dry builds do not prove packages build.
ONNX Runtime uses the standard CPU derivation; Thunderbird uses upstream binaries.
Desktop llama.cpp CUDA builds target compute capability 7.5 for the RTX 2080 Ti.
Changing GPUs may require updating the architecture in `flake.nix`; the first
build after changing it rebuilds the package.
Shared build limits and caches live in `modules/core/nix.nix` and take effect after
activation.

- Replace the Surface's placeholder filesystem and swap UUIDs before deployment.
- Keep a previous boot generation. If login fails, use Ctrl+Alt+F3 or boot it.
- Test boot, encrypted-root unlock, login, and resume on the actual hardware.
- Preserve the desktop's non-COW, uncompressed Btrfs swapfile. Hibernation is not
  configured by the shared memory policy.

The desktop enables experimental [gpu-unlock](https://github.com/Zagitta/gpu-unlock)
for its RTX 2080 Ti at PCI address `0000:01:00.0`. It runs before the NVIDIA
driver in the initrd; retain an older boot generation in case GPU initialization
fails. After reboot, check `journalctl -k -b | grep gpu_unlock` for the unlock
result. Update the target address in `hosts/desktop/graphics.nix` if the GPU moves.

## Tern and desktop appearance

On `desktop`, import Stencil's private release archive before rebuilding:

```sh
nix-store --add-fixed sha256 ~/Downloads/Tern-0.9.44-linux-x86_64.tar.gz
```

Keep the archive locally so you can reimport it after garbage collection. Do not
commit it or upload it to a public cache.

Noctalia reads wallpapers from `~/Pictures/Wallpapers` at runtime. Drop images or
symlink a collection there; no rebuild is needed. In Hyprland, **Super+Shift+W**
opens the wallpaper picker, which also offers palette and wallpaper-derived theme
selection. **Super+Shift+T** toggles light/dark. Apps with fixed Stylix palettes
keep their declared colors.

## Maintenance

- Update inputs with `nix flake update`, then validate. Do not bump
  `system.stateVersion` or `home.stateVersion` for routine updates.
- Helium is pinned separately in `users/sevi/browser.nix`; update its version and
  SHA-256 together from [upstream releases](https://github.com/imputnet/helium-linux/releases).
  Helium disables built-in password saving and passkeys.
  Colab compatibility pins are also independent of `flake.lock`.
- The Anki override in `users/sevi/apps.nix` supplies missing offline build
  dependencies. Remove it once nixpkgs supplies them.
- Recheck the VT2 overrides in `modules/core/boot-choreography.nix` after nixpkgs
  updates: greetd's TTY, getty dependencies, and autovt masking must agree.
- `modules/core/memory-and-swap.nix` limits nix-daemon memory; large builds can be
  throttled or killed. Zram is preferred over disk swap, not a guarantee against
  disk I/O or application stalls.
