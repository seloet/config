# NixOS configuration

Shared NixOS and Home Manager configuration for `desktop`, `desktop-home`, `laptop`, and `surface`,
with Hyprland and Stylix. Hosts extend `baseSystem` in `flake.nix`; hardware
settings live in `hosts/<host>/`. `installer` is a separate minimal ISO.

## Validate and deploy

New files must be tracked by Git before a Git-backed flake can evaluate them.

```sh
nix flake check --no-build
nixos-rebuild dry-build --flake .#desktop
sudo nixos-rebuild boot --flake .#desktop
```

Use the configuration matching the target machine, then reboot.
Both desktops use ext4. The `desktop-home` installer can mount the existing
root and EFI partitions by UUID without formatting. `/home` is on the root
partition, so formatting it also erases user data. For a first install without
CUDA inference builds, choose `desktop-cpu` or `desktop-home-cpu` via the
installer's CPU bootstrap option. Rebuild with the normal host name for CUDA.
Evaluation and dry builds do not prove packages build.
ONNX Runtime uses the standard CPU derivation; Thunderbird uses upstream binaries.
Desktop CUDA builds target compute capability `75` by default (`desktop`, RTX 2080 Ti),
while `desktop-home` targets `61;75` with CUDA 12.9 for its RTX 2060 + GTX 1050 Ti pair.
Changing `profiles.workstation.cudaArchitectures` rebuilds CUDA packages on the first switch.
Nix runs up to two builds at once, with eight cores per build on the desktops
and four elsewhere. These limits apply after activation to builders that
respect Nix's core count.

- Replace the Surface's placeholder filesystem and swap UUIDs before deployment.
- Keep a previous boot generation. If login fails, use Ctrl+Alt+F3 or boot it.
- Test boot, login, and resume on the actual hardware.
- Disk swap is host-specific. `desktop-home` uses only zram.

The desktop enables experimental [gpu-unlock](https://github.com/Zagitta/gpu-unlock)
for its RTX 2080 Ti at PCI address `0000:01:00.0`. It runs before the NVIDIA
driver in the initrd; retain an older boot generation in case GPU initialization
fails. After reboot, check `journalctl -k -b | grep gpu_unlock` for the unlock
result. Update the target address in `hosts/desktop/graphics.nix` if the GPU moves.

## Tern and desktop appearance

Both desktops fetch the pinned [Tern Linux x86-64 release](https://build.stencil.so/tern)
automatically. Update the version, build URL and SHA-256 together in
`packages/tern.nix`. To try it without rebuilding the system, run `nix run .#tern`.

Noctalia reads wallpapers from `~/Pictures/Wallpapers` at runtime. Drop images or
symlink a collection there; no rebuild is needed. In Hyprland, **Super+Shift+W**
opens the wallpaper picker, which also offers palette and wallpaper-derived theme
selection. **Super+Shift+T** toggles light/dark. Apps with fixed Stylix palettes
keep their declared colors.

## Git

Set your preferred commit email in `~/.config/git/private` under `[user]`.
Otherwise Git uses the GitHub noreply address. Run `gh auth login` to authenticate
GitHub HTTPS operations.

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
