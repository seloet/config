{ config, lib, pkgs, ... }:

{
  networking.networkmanager.enable = true;
  services.tailscale.enable = true;

  virtualisation.docker.enable = true;

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber = {
      enable = true;
      # Baseus Bass EH10 NC replies to PipeWire's dummy call (+CIEV: 2,1) with AT+BCC/AT+BCS,
      # causing PipeWire to tear down the active SCO transport immediately after connect.
      extraConfig."51-bluez-baseus-no-dummy-call" = {
        "monitor.bluez.rules" = [
          {
            matches = [
              { "device.name" = "bluez_card.A4_40_3E_21_42_35"; }
            ];
            actions.update-props = {
              "bluez5.disable-dummy-call" = true;
            };
          }
        ];
      };
    };
  };

  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.printing = {
    enable = true;
    drivers = [ (pkgs.hplipWithPlugin.override { withQt5 = false; }) ];
  };
  services.avahi = {
    enable = true;
    nssmdns4 = true;
  };

  systemd.services.avahi-daemon = lib.mkIf config.services.avahi.enable {
    # ProtectSystem=strict otherwise makes the PID file read-only to Avahi.
    serviceConfig.ReadWritePaths = [ "/run/avahi-daemon" ];
  };
}
