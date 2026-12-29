{
  config,
  lib,
  pkgs,
  inputs,
  modulesPath,
  ...
}:

let
  repoUrl = "https://github.com/seloet/config.git";
  bundledConfig = inputs.self.outPath;
  desktopHome = inputs.self.nixosConfigurations.desktop-home.config;
  storage = lib.filterAttrs (path: _: lib.hasPrefix "/mnt/" path) desktopHome.fileSystems;

  installScript = pkgs.writeShellApplication {
    name = "install-seloet-config";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      util-linux
      gnugrep
      findutils
      git
      curl
      cryptsetup
      btrfs-progs
      parted
      dosfstools
      e2fsprogs
      networkmanager
      nixos-install-tools
    ];
    text = ''
      set -euo pipefail

      if [[ "''${EUID}" -ne 0 ]]; then
        exec sudo "$0" "$@"
      fi

      REPO_URL="${repoUrl}"
      BUNDLED_CONFIG="${bundledConfig}"

      bold="\033[1m"
      green="\033[1;32m"
      yellow="\033[1;33m"
      red="\033[1;31m"
      reset="\033[0m"

      info() { printf "%b==>%b %b%s%b\n" "$green" "$reset" "$bold" "$*" "$reset"; }
      warn() { printf "%b==> WARNING:%b %s\n" "$yellow" "$reset" "$*"; }
      err()  { printf "%b==> ERROR:%b %s\n" "$red" "$reset" "$*" >&2; }

      partition_path() {
        local disk="$1"
        local part_num="$2"
        if [[ "$disk" =~ [0-9]$ ]]; then
          printf "%sp%s" "$disk" "$part_num"
        else
          printf "%s%s" "$disk" "$part_num"
        fi
      }

      check_network() {
        curl -fsSLI --max-time 5 https://cache.nixos.org >/dev/null 2>&1
      }

      ensure_network() {
        while ! check_network; do
          warn "No internet connection detected."
          printf "  [1] Open NetworkManager TUI (nmtui) to connect Wi-Fi/Ethernet\n"
          printf "  [2] Re-check connection\n"
          printf "  [3] Continue offline (uses bundled flake snapshot)\n"
          read -r -p "Select option [1]: " net_choice
          net_choice="''${net_choice:-1}"
          case "$net_choice" in
            1) nmtui || true ;;
            2) ;;
            3) return 0 ;;
            *) ;;
          esac
        done
        info "Network connectivity verified."
      }

      mount_desktop_home_existing() {
        local luks_dev=${lib.escapeShellArg desktopHome.boot.initrd.luks.devices.root.device}
        local efi_dev=${lib.escapeShellArg desktopHome.fileSystems."/boot".device}
        if [[ ! -b "$luks_dev" || ! -b "$efi_dev" ]]; then
          err "Expected desktop-home disks not found. Check the UUIDs or mount manually."
          exit 1
        fi
        if mountpoint -q /mnt; then
          err "/mnt is already mounted. Use the existing mounts option instead."
          exit 1
        fi
        if [[ -e /dev/mapper/root ]]; then
          if ! cryptsetup status root | grep -Fw "$(readlink -f "$luks_dev")" >/dev/null; then
            err "/dev/mapper/root does not match the desktop-home LUKS device."
            exit 1
          fi
        else
          cryptsetup open "$luks_dev" root
        fi

        info "Mounting btrfs subvolumes (@, @home, @log) without formatting..."
        mkdir -p /mnt
        mount -o subvol=@,compress=zstd /dev/mapper/root /mnt
        mkdir -p /mnt/home /mnt/var/log /mnt/boot
        mount -o subvol=@home,compress=zstd /dev/mapper/root /mnt/home
        mount -o subvol=@log,compress=zstd /dev/mapper/root /mnt/var/log
        mount "$efi_dev" /mnt/boot

        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (path: fs: ''
          if [[ -b ${lib.escapeShellArg fs.device} ]]; then
            mkdir -p ${lib.escapeShellArg "/mnt${path}"}
            mount ${lib.escapeShellArg fs.device} ${lib.escapeShellArg "/mnt${path}"}
          fi
        '') storage)}
      }

      wipe_and_partition_disk() {
        info "Available disks:"
        lsblk -d -o NAME,SIZE,MODEL,TYPE
        echo
        read -r -p "Enter target disk to WIPE (e.g. /dev/nvme0n1 or /dev/sda): " disk
        if [[ ! -b "$disk" ]]; then
          err "Block device ''${disk} does not exist."
          exit 1
        fi

        read -r -p "Swap size in GiB (0 for no swap) [8]: " swap_gib
        swap_gib="''${swap_gib:-8}"

        warn "ALL DATA ON ''${disk} WILL BE PERMANENTLY ERASED!"
        read -r -p "Type 'wipe ''${disk}' to confirm: " confirm
        if [[ "$confirm" != "wipe ''${disk}" ]]; then
          err "Confirmation did not match. Aborting."
          exit 1
        fi

        info "Partitioning ''${disk}..."
        wipefs -a "$disk"
        parted -s "$disk" -- mklabel gpt
        parted -s "$disk" -- mkpart ESP fat32 1MiB 1025MiB
        parted -s "$disk" -- set 1 esp on

        local efi_part=""
        local swap_part=""
        local root_part=""
        efi_part="$(partition_path "$disk" 1)"

        if [[ "$swap_gib" -gt 0 ]]; then
          local swap_end_mib=$(( 1025 + swap_gib * 1024 ))
          parted -s "$disk" -- mkpart swap linux-swap 1025MiB "''${swap_end_mib}MiB"
          parted -s "$disk" -- mkpart root ext4 "''${swap_end_mib}MiB" 100%
          swap_part="$(partition_path "$disk" 2)"
          root_part="$(partition_path "$disk" 3)"
        else
          parted -s "$disk" -- mkpart root ext4 1025MiB 100%
          root_part="$(partition_path "$disk" 2)"
        fi

        udevadm settle

        info "Formatting partitions..."
        mkfs.fat -F 32 -n BOOT "$efi_part"
        if [[ -n "$swap_part" ]]; then
          mkswap -L swap "$swap_part"
          swapon "$swap_part" || true
        fi
        mkfs.ext4 -F -L nixos "$root_part"

        udevadm settle

        info "Mounting ''${root_part} -> /mnt and ''${efi_part} -> /mnt/boot..."
        mkdir -p /mnt
        mount "$root_part" /mnt
        mkdir -p /mnt/boot
        mount -o umask=0077 "$efi_part" /mnt/boot

        UPDATE_HW_CONFIG=1
      }

      mount_custom_partitions() {
        info "Available partitions:"
        lsblk -o NAME,SIZE,FSTYPE,UUID,LABEL,MOUNTPOINTS
        echo
        read -r -p "Enter root partition (e.g. /dev/nvme0n1p2): " root_part
        if [[ ! -b "$root_part" ]]; then
          err "Partition ''${root_part} does not exist."
          exit 1
        fi
        read -r -p "Format ''${root_part} as ext4? [y/N]: " fmt_root
        if [[ "''${fmt_root,,}" == "y" ]]; then
          mkfs.ext4 -F -L nixos "$root_part"
        fi

        read -r -p "Enter EFI boot partition (e.g. /dev/nvme0n1p1): " efi_part
        if [[ ! -b "$efi_part" ]]; then
          err "Partition ''${efi_part} does not exist."
          exit 1
        fi
        read -r -p "Format ''${efi_part} as FAT32? [y/N]: " fmt_efi
        if [[ "''${fmt_efi,,}" == "y" ]]; then
          mkfs.fat -F 32 -n BOOT "$efi_part"
        fi

        read -r -p "Enter swap partition (leave blank for none): " swap_part
        if [[ -n "$swap_part" ]]; then
          swapon "$swap_part" || true
        fi

        mkdir -p /mnt
        mount "$root_part" /mnt
        mkdir -p /mnt/boot
        mount "$efi_part" /mnt/boot

        read -r -p "Regenerate hardware-configuration.nix for these partitions? [Y/n]: " regen_hw
        if [[ "''${regen_hw:-Y}" =~ ^[Yy]$ ]]; then
          UPDATE_HW_CONFIG=1
        fi
      }

      clear
      printf "%b============================================================%b\n" "$bold" "$reset"
      printf "%b        seloet/config - Interactive NixOS Installer         %b\n" "$bold" "$reset"
      printf "%b        Repository: %s%b\n" "$bold" "$REPO_URL" "$reset"
      printf "%b============================================================%b\n\n" "$bold" "$reset"

      info "Detected block devices:"
      lsblk -o NAME,SIZE,TYPE,FSTYPE,UUID,MOUNTPOINTS
      echo

      ensure_network
      echo

      info "Select target host configuration from flake.nix:"
      printf "  [1] desktop       (fresh ext4 install; user: sevi,    layout: us, NVIDIA/CUDA)\n"
      printf "  [2] laptop        (user: severin, layout: ch, ext4 + LocalAssistant)\n"
      printf "  [3] surface       (user: severin, layout: sg, Microsoft Surface Pro Intel)\n"
      printf "  [4] desktop-home  (preserve LUKS+Btrfs @/@home/@log; user: sevi, layout: us, NVIDIA/CUDA)\n"
      printf "  [q] Quit to shell\n"
      read -r -p "Host choice: " host_choice

      case "$host_choice" in
        1|desktop)
          TARGET_HOST="desktop"
          TARGET_USER="sevi"
          ;;
        4|desktop-home)
          TARGET_HOST="desktop-home"
          TARGET_USER="sevi"
          ;;
        2|laptop)
          TARGET_HOST="laptop"
          TARGET_USER="severin"
          ;;
        3|surface)
          TARGET_HOST="surface"
          TARGET_USER="severin"
          ;;
        q|Q)
          info "Exiting to shell. Run 'sudo install-seloet-config' anytime to restart."
          exit 0
          ;;
        *)
          err "Invalid selection: ''${host_choice}"
          exit 1
          ;;
      esac

      echo
      UPDATE_HW_CONFIG=0
      info "Select disk setup mode for ''${TARGET_HOST}:"
      if [[ "$TARGET_HOST" == "desktop-home" ]]; then
        printf "  [1] Unlock & mount existing LUKS + Btrfs (@, @home, @log) - preserves /home\n"
      else
        printf "  [1] Wipe and partition a disk fresh (GPT: EFI + swap + ext4)\n"
      fi
      printf "  [2] Select and mount existing partitions manually\n"
      printf "  [3] Use /mnt as already mounted\n"
      read -r -p "Disk mode: " disk_mode
      case "$disk_mode" in
        1)
          if [[ "$TARGET_HOST" == "desktop-home" ]]; then
            mount_desktop_home_existing
          else
            wipe_and_partition_disk
          fi
          ;;
        2) mount_custom_partitions ;;
        3)
          if ! mountpoint -q /mnt || ! mountpoint -q /mnt/boot; then
            err "Mount the target root at /mnt and EFI partition at /mnt/boot first."
            exit 1
          fi
          ;;
        *) err "Invalid disk mode selection."; exit 1 ;;
      esac

      echo
      CONFIG_DIR="/mnt/home/''${TARGET_USER}/config"
      mkdir -p "/mnt/home/''${TARGET_USER}"

      if [[ -d "''${CONFIG_DIR}/.git" ]]; then
        info "Found existing repository at ''${CONFIG_DIR}."
        if check_network; then
          read -r -p "Pull latest changes from ''${REPO_URL}? [Y/n]: " pull_choice
          if [[ "''${pull_choice:-Y}" =~ ^[Yy]$ ]]; then
            if ! (git -C "$CONFIG_DIR" fetch origin && git -C "$CONFIG_DIR" pull --ff-only); then
              warn "Could not fast-forward; keeping local checkout state."
            fi
          fi
        fi
      else
        if [[ -e "$CONFIG_DIR" ]]; then
          backup_dir="''${CONFIG_DIR}.bak.$(date +%s)"
          warn "Moving existing non-git ''${CONFIG_DIR} to ''${backup_dir}"
          mv "$CONFIG_DIR" "$backup_dir"
        fi
        if check_network && git clone "$REPO_URL" "$CONFIG_DIR"; then
          info "Cloned ''${REPO_URL} into ''${CONFIG_DIR}."
        else
          warn "Cloning from GitHub failed or offline; copying bundled flake from ISO..."
          mkdir -p "$CONFIG_DIR"
          cp -a "$BUNDLED_CONFIG/." "$CONFIG_DIR/"
          chmod -R u+w "$CONFIG_DIR"
        fi
      fi

      hw_file="''${CONFIG_DIR}/hosts/''${TARGET_HOST}/hardware-configuration.nix"
      if [[ "$UPDATE_HW_CONFIG" -eq 1 ]] || grep -q 'REPLACE-' "$hw_file"; then
        info "Generating hardware configuration at ''${hw_file}..."
        nixos-generate-config --root /mnt --show-hardware-config > "$hw_file.new"
        mv "$hw_file.new" "$hw_file"
      fi

      if [[ ! -s "$hw_file" ]] || grep -q 'REPLACE-' "$hw_file"; then
        err "Hardware configuration ''${hw_file} still contains placeholder UUIDs."
        err "Mount the target partitions under /mnt and regenerate it before installing."
        exit 1
      fi

      INSTALL_HOST="$TARGET_HOST"
      if [[ "$TARGET_HOST" == "desktop" || "$TARGET_HOST" == "desktop-home" ]]; then
        echo
        info "Desktop LLM backend option:"
        printf "  [1] Full CUDA build (repo default: builds llama.cpp with CUDA during install)\n"
        printf "  [2] Fast CPU bootstrap (installs with CPU backend first; switch to CUDA after boot)\n"
        read -r -p "LLM backend mode [1]: " llm_choice
        llm_choice="''${llm_choice:-1}"
        case "$llm_choice" in
          1) ;;
          2) INSTALL_HOST="''${TARGET_HOST}-cpu" ;;
          *) err "Invalid LLM backend selection: ''${llm_choice}"; exit 1 ;;
        esac
      fi

      echo
      info "Installation summary:"
      printf "  Host:        %s\n" "$TARGET_HOST"
      printf "  User:        %s\n" "$TARGET_USER"
      printf "  Flake path:  %s#%s\n" "$CONFIG_DIR" "$INSTALL_HOST"
      echo
      lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
      echo

      read -r -p "Proceed with nixos-install? [Y/n]: " go_install
      if [[ ! "''${go_install:-Y}" =~ ^[Yy]$ ]]; then
        info "Aborted before nixos-install. Mounts remain at /mnt."
        exit 0
      fi

      info "Running nixos-install --flake ''${CONFIG_DIR}#''${INSTALL_HOST}..."
      nixos-install --flake "''${CONFIG_DIR}#''${INSTALL_HOST}" --no-root-passwd

      info "Fixing ownership of /home/''${TARGET_USER}/config..."
      nixos-enter --root /mnt -c "chown -R ''${TARGET_USER}:''${TARGET_USER} /home/''${TARGET_USER}/config" || true

      echo
      read -r -p "Set or update password for user '''''${TARGET_USER}''' now? [Y/n]: " set_pw
      if [[ "''${set_pw:-Y}" =~ ^[Yy]$ ]]; then
        nixos-enter --root /mnt -c "passwd ''${TARGET_USER}" || true
      fi

      echo
      info "Installation of '''''${TARGET_HOST}''' complete!"
      read -r -p "Reboot now? [y/N]: " do_reboot
      if [[ "''${do_reboot,,}" == "y" ]]; then
        reboot
      fi
    '';
  };
in
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
  ];

  networking.hostName = "seloet-installer";
  networking.wireless.enable = lib.mkForce false;

  image.baseName = lib.mkForce "nixos-seloet-installer";
  isoImage.squashfsCompression = "zstd -Xcompression-level 6";

  nix.settings = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  environment.etc."seloet-config".source = bundledConfig;

  # Include flake inputs in the ISO Nix store so flake evaluation works without re-fetching inputs.
  system.extraDependencies = [
    bundledConfig
    inputs.nixpkgs.outPath
    inputs.home-manager.outPath
    inputs.autolith.outPath
    inputs.noctalia.outPath
    inputs.stylix.outPath
    inputs.herdr.outPath
    inputs.llm-agents.outPath
    inputs.nixos-hardware.outPath
  ];

  environment.systemPackages = with pkgs; [
    installScript
    git
    cryptsetup
    btrfs-progs
    parted
    gptfdisk
    dosfstools
    e2fsprogs
    nvme-cli
    pciutils
    usbutils
    curl
    jq
    neovim
  ];

  services.getty.helpLine = lib.mkAfter ''

    Run `sudo install-seloet-config` to launch the interactive seloet/config installer.
  '';

  programs.bash.loginShellInit = ''
    if [[ "$(tty)" == "/dev/tty1" && ! -f /tmp/seloet-installer-autoran ]]; then
      touch /tmp/seloet-installer-autoran
      sudo install-seloet-config || true
    fi
  '';
}
