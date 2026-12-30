{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  cfg = config.profiles.workstation;
in
{
  imports = [ ../core/services.nix ];

  options.profiles.workstation = {
    enable = lib.mkEnableOption "full workstation profile";
    user = lib.mkOption {
      description = "Primary user account name (forwarded from modules.core.user).";
      type = lib.types.str;
      default = "severin";
    };
    keyboard = lib.mkOption {
      description = "Hyprland keyboard layout for this host.";
      type = lib.types.str;
      default = "ch";
    };
    localAssistant = lib.mkEnableOption "the LocalAssistant service and Noctalia widget";
    nasMount = lib.mkEnableOption "the Synology NAS user mount";
    monitors = lib.mkOption {
      description = "Monitor definitions forwarded to the user's Hyprland configuration.";
      default = [ ];
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            output = lib.mkOption { type = lib.types.str; };
            mode = lib.mkOption { type = lib.types.str; };
            position = lib.mkOption { type = lib.types.str; };
            scale = lib.mkOption { type = lib.types.number; };
            transform = lib.mkOption {
              type = lib.types.nullOr lib.types.int;
              default = null;
            };
          };
        }
      );
    };
    portableWidgets = lib.mkOption {
      description = "Enable laptop-only widgets, applications, and power services.";
      type = lib.types.bool;
      default = false;
    };
    automaticSuspend = lib.mkOption {
      description = "Suspend the workstation after 30 minutes idle.";
      type = lib.types.bool;
      default = false;
    };
    llmBackend = lib.mkOption {
      description = "Acceleration backend used to build local LLM tools.";
      type = lib.types.enum [
        "cpu"
        "cuda"
      ];
      default = "cpu";
    };
    cudaArchitectures = lib.mkOption {
      description = "Semicolon-separated CMAKE_CUDA_ARCHITECTURES list for CUDA LLM builds.";
      type = lib.types.str;
      default = "75";
    };
    cudaVersion = lib.mkOption {
      description = "CUDA package set for llama-cpp builds ('12_9' for 580-branch drivers or Pascal GPUs).";
      type = lib.types.enum [
        "default"
        "12_9"
      ];
      default = "default";
    };
    hexVulkanDevice = lib.mkOption {
      description = "GGML_VK_VISIBLE_DEVICES value restricting Hex to specific Vulkan GPUs (null uses all).";
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.monitors != [ ];
        message = "profiles.workstation.monitors must contain at least one monitor.";
      }
    ];

    modules.core.user = cfg.user;

    modules.desktop.hyprland.enable = true;
    boot.kernelPackages = pkgs.linuxPackages_zen;

    nix = {
      optimise = {
        automatic = true;
        dates = [ "weekly" ];
      };
      gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 30d";
      };
    };

    virtualisation.docker.enableOnBoot = false;

    # Spotifast stores its Spotify grants in Secret Service. greetd uses login's PAM stack.
    services.gnome.gnome-keyring.enable = true;
    services.gnome.gcr-ssh-agent.enable = false;

    services.power-profiles-daemon.enable = cfg.portableWidgets;
    services.upower.enable = cfg.portableWidgets;

    users.users."${cfg.user}".extraGroups =
      lib.optionals config.virtualisation.docker.enable [ "docker" ];
    environment.systemPackages = with pkgs; [
      (pkgs.callPackage ../../packages/google-colab-cli.nix { })
      curl
      wget
      (python3.withPackages (ps: [ ps.requests ]))
      ntfs3g
      usbutils
      pciutils
      mosh
      kdePackages.kdeconnect-kde
      inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
    ]
    ++ lib.optionals config.virtualisation.docker.enable [ pkgs.docker-compose ];

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      extraSpecialArgs = { inherit inputs; inherit (cfg) user; };
      users."${cfg.user}" = {
        imports = [
          ../../users/sevi/sevi.nix
          ../../users/sevi/moshi.nix
          inputs.noctalia.homeModules.default
        ]
        ++ lib.optionals cfg.localAssistant [
          inputs.local-assistant.homeManagerModules.default
          ../../users/sevi/local-assistant.nix
        ]
        ++ lib.optionals cfg.nasMount [
          ../../users/sevi/nas-mount.nix
        ];
      };
    };
  };
}
