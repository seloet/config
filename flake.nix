{
  nixConfig = {
    extra-experimental-features = [
      "nix-command"
      "flakes"
    ];
    extra-substituters = [ "https://cache.numtide.com" "https://symbolics.cachix.org" ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "symbolics.cachix.org-1:Wdgpxequ4fzP4FAckIf4MqMG9OpNxWz6CttNwiGf4AI="
    ];
  };

  description = "Dendritic Multi-Host System Layout";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia = {
      url = "github:noctalia-dev/noctalia";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    local-assistant = {
      url = "path:./vendor/local-assistant";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    herdr = {
      url = "github:herdrdev/herdr/v0.9.5";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
    };
    autolith.url = "github:lambda-symbolics/autolith";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      stylix,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      cudaForArchs = archs: package: package.overrideAttrs (old: {
        cmakeFlags = builtins.filter (flag: !(nixpkgs.lib.hasPrefix "-DCMAKE_CUDA_ARCHITECTURES:" flag)) old.cmakeFlags
          ++ [ (nixpkgs.lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" archs) ];
      });
      desktopCuda = cudaForArchs "75";
      cpuBootstrap = host: host.extendModules {
        modules = [ { profiles.workstation.llmBackend = "cpu"; } ];
      };
      baseSystem = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs; };
        modules = [
          home-manager.nixosModules.home-manager
          stylix.nixosModules.stylix
          ./modules/core/base.nix
          ./modules/core/nix.nix
          ./modules/core/memory-and-swap.nix
          ./modules/core/boot-choreography.nix
          ./modules/desktop/hyprland.nix
          ./modules/themes/stylix.nix
          {
            seloet.bootChoreography.enable = true;
          }
        ];
      };
    in
    {
      lib = {
        inherit desktopCuda cudaForArchs;
      };
      packages.${system} = {
        tern = nixpkgs.legacyPackages.${system}.callPackage ./packages/tern.nix { };
        installer-iso = self.nixosConfigurations.installer.config.system.build.isoImage;
      };

      nixosConfigurations = {
        laptop = baseSystem.extendModules {
          modules = [ ./hosts/laptop/configuration.nix ];
        };

        desktop = baseSystem.extendModules {
          modules = [ ./hosts/desktop/configuration.nix ];
        };

        desktop-home = baseSystem.extendModules {
          modules = [ ./hosts/desktop-home/configuration.nix ];
        };

        desktop-cpu = cpuBootstrap self.nixosConfigurations.desktop;
        desktop-home-cpu = cpuBootstrap self.nixosConfigurations.desktop-home;

        surface = baseSystem.extendModules {
          modules = [
            ./hosts/surface/configuration.nix
            inputs.nixos-hardware.nixosModules.microsoft-surface-pro-intel
          ];
        };

        installer = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            ./modules/core/nix.nix
            ./hosts/installer/configuration.nix
          ];
        };
      };
    };
}
