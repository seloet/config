{ osConfig, lib, ... }:

let
  monitorConfig = lib.concatMapStringsSep "\n" (monitor: ''
    hl.monitor({
      output = ${builtins.toJSON monitor.output},
      mode = ${builtins.toJSON monitor.mode},
      position = ${builtins.toJSON monitor.position},
      scale = ${toString monitor.scale},
      ${lib.optionalString (monitor.transform != null) "transform = ${toString monitor.transform},"}
    })
  '') osConfig.profiles.workstation.monitors;
in
{
  programs.hyprlock.enable = true;
  services.hyprpolkitagent.enable = true;

  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on";
      };

      listener = [
        {
          timeout = 300;
          on-timeout = "loginctl lock-session";
        }
        {
          timeout = 330;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
      ]
      ++ lib.optionals osConfig.profiles.workstation.automaticSuspend [
        {
          timeout = 1800;
          on-timeout = "systemctl suspend";
        }
      ];
    };
  };

  wayland.windowManager.hyprland = {
    enable = true;
    systemd.enable = true;
    configType = "lua";

    # Keep KeePassXC on demand; login must not trigger database unlock prompts.
    extraConfig = ''
      local mod = "SUPER"

      ${monitorConfig}

      hl.env("XCURSOR_SIZE", "24")
      hl.env("HYPRCURSOR_SIZE", "24")

      hl.on("hyprland.start", function()
        hl.exec_cmd("noctalia")
        hl.exec_cmd("kdeconnectd")
        hl.exec_cmd("hex start")
      end)

      hl.config({
        input = {
          kb_layout = ${builtins.toJSON osConfig.profiles.workstation.keyboard},
        },
        general = {
          gaps_in = 0,
          gaps_out = 0,
          border_size = 0,
          layout = "dwindle",
        },

        ${lib.optionalString osConfig.profiles.workstation.portableWidgets ''
        decoration = {
          blur = { enabled = false },
          shadow = { enabled = false },
        },
        ''}

        misc = {
          key_press_enables_dpms = true,
        },

        dwindle = {
          force_split = 0,
          preserve_split = false,
          smart_split = false,
          split_width_multiplier = 1.0,
        },
      })

      hl.window_rule({
        name = "fsel-window",
        match = { title = "^(fsel)$" },
        float = true,
        size = "850 500",
        center = true,
      })

      hl.bind(mod .. " + RETURN", hl.dsp.exec_cmd("foot"))
      hl.bind(mod .. " + V", hl.dsp.exec_cmd("ghostty -e nvim"))
      hl.bind(mod .. " + B", hl.dsp.exec_cmd("helium"))
      hl.bind(mod .. " + SHIFT + F", hl.dsp.exec_cmd("ghostty -e yazi"))
      hl.bind(mod .. " + SHIFT + W", hl.dsp.exec_cmd("noctalia msg panel-toggle wallpaper"))
      hl.bind(mod .. " + SHIFT + T", hl.dsp.exec_cmd("noctalia msg theme-mode-toggle"))
      hl.bind(mod .. " + W", hl.dsp.window.close())
      hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
      hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd("ghostty --title=fsel -e fsel --detach"))

      hl.bind(mod .. " + H", hl.dsp.focus({ direction = "left" }))
      hl.bind(mod .. " + L", hl.dsp.focus({ direction = "right" }))
      hl.bind(mod .. " + K", hl.dsp.focus({ direction = "up" }))
      hl.bind(mod .. " + J", hl.dsp.focus({ direction = "down" }))
      hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | wl-copy]]))

      for workspace = 1, 10 do
        local key = workspace % 10
        hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
        hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
      end

      local mediaBindOptions = { locked = true, repeating = true }
      hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), mediaBindOptions)
      hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), mediaBindOptions)
      hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), mediaBindOptions)
      hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set +5%"), mediaBindOptions)
      hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), mediaBindOptions)

      hl.bind(mod .. " + ESCAPE", hl.dsp.exec_cmd("foot --title=fsel --app-id=fsel ${./scripts/power-menu.sh}"))

      hl.bind("mouse:275", hl.dsp.global("anomaly.hex:dictation"))
      hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
      hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
    '';
  };
}
