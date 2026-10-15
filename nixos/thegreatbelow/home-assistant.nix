{
  lib,
  config,
  pkgs,
  selfPkgs,
  home-assistant-theme-material-you,
  home-assistant-scheduler-card,
  ...
}:
let
  inherit (lib) concatMapAttrs mapAttrs;
  cfg = config.services.home-assistant;
in
{
  services.home-assistant = {
    enable = true;
    extraComponents = [
      "webostv"
      "esphome"
      "fritz"
      "local_calendar"
      "motionblinds_ble"
      "mqtt"
      "tasmota"
      "wled"
      "zha"
    ];
    customComponents = with selfPkgs; [
      homeassistant-localtuya
      homeassistant-material-symbols
      homeassistant-node-red
      homeassistant-scheduler-component
      homeassistant-circadian-lighting
    ];
    customLovelaceModules =
      with pkgs.home-assistant-custom-lovelace-modules;
      [
        bubble-card
        card-mod
      ]
      ++ (with selfPkgs; [
        homeassistant-scheduler-card
        homeassistant-material-you-utilities
      ]);
    config = {
      http = {
        server_host = "::1";
      };
      frontend = {
        themes = "!include_dir_merge_named themes";
        extra_module_url = map (
          card: "/local/nixos-lovelace-modules/${card.entrypoint or (card.pname + ".js")}?${card.version}"
        ) cfg.customLovelaceModules;
      };
      panel_custom = [
        {
          name = "material-you-panel";
          url_path = "material-you-configuration";
          sidebar_title = "Material You Utilities";
          sidebar_icon = "mdi:material-design";
          module_url = "/local/nixos-lovelace-modules/material-you-utilities.min.js";
        }
      ];
      # frontend.themes = "!include themes/bubble.yaml";
      circadian_lighting = {
        sunrise_time = "7:00";
        sunset_time = "19:00";
        interval = 300;
        transition = 295;
      };
      switch = [ {
        platform = "circadian_lighting";
        lights_ct = [ "light.zimmer" ];
        sleep_colortemp = 4100;
        initial_transition = 60;
      } ];
    };
  };

  # Themes
  # This would be nice as a reusable module
  systemd.tmpfiles.settings.home-assistant-themes =
    let
      user = "hass";
      group = user;
    in
    concatMapAttrs
      (path: value: {
        "/var/lib/hass/${path}" = mapAttrs (type: cfg: ({ inherit user group; } // cfg)) value;
      })
      {
        "themes".d = { };
        "themes/material_you.yaml".L = {
          argument = "${home-assistant-theme-material-you}/themes/material_you.yaml";
        };
        "www/fonts".d = { };
        "www/fonts/figtree.ttf".L = {
          argument = "${pkgs.google-fonts}/share/fonts/truetype/Figtree[wght].ttf";
        };
        "www/fonts/figtree-italic.ttf".L = {
          argument = "${pkgs.google-fonts}/share/fonts/truetype/Figtree-Italic[wght].ttf";
          # WARN: requires manual setup (add as lovelace resource)
        };
        "www/fonts.css".L = {
          argument =
            (pkgs.writeText "fonts.css" ''
              @font-face {
                font-family: 'Figtree';
                font-style: normal;
                font-weight: 300 900;
                font-display: swap;
                src: url('./fonts/figtree.ttf') format('truetype');
              }
              @font-face {
                font-family: 'Figtree';
                font-style: italic;
                font-weight: 300 900;
                font-display: swap;
                src: url('./fonts/figtree-italic.ttf') format('truetype');
              }
            '').outPath;
        };
      };
}
