{
  config,
  pkgs,
  selfPkgs,
  unstablePkgs,
  lib,
  fasttext-lid,
  ...
}:

{
  imports = [
    ./vscode.nix
  ];

  environment.systemPackages =
    (with pkgs; [
      adw-gtk3
      adwaita-icon-theme-legacy
      chromium
      evolution
      firefox
      gnome-tweaks
      keepassxc
      mpv
      mutter # gdctl
      obsidian
      pandoc
      solaar
      texliveMedium
      xclip # clipboard support for term apps (neovim, ssh) (works on gnome, while wl-clipboard does not)
      zotero
    ])
    ++ (with pkgs.gnomeExtensions; [
      appindicator
      blur-my-shell
      burn-my-windows
      gjs-osk
      just-perfection
      removable-drive-menu
      steal-my-focus-window
    ])
    # TODO: switch to stable once available
    ++ (with unstablePkgs.gnomeExtensions; [
      o-tiling
    ])
    ++ (with pkgs.kdePackages; [
      breeze
      ocean-sound-theme
      qtstyleplugin-kvantum
    ]);

  fonts.packages = with pkgs; [
    fira-code
    inter
    nerd-fonts.fira-code
    newcomputermodern
  ];

  # TODO: this should be in like, desktop.nix or something...
  # TODO: look at TODOs xd
  networking.networkmanager.enable = true;

  boot = {
    plymouth = {
      enable = true;
      themePackages = [
        pkgs.adi1090x-plymouth-themes
      ];
      theme = "sphere";
    };
    # Display Plymouth via UEFI framebuffer ("flicker-free boot")
    kernelParams = [
      "plymouth.use-simpledrm"
    ];
    # Hide the OS choice for bootloaders.
    # It's still possible to open the bootloader list by pressing any key
    # It will just not appear on screen unless a key is pressed
    loader.timeout = 0;

    # Backlight control driver for external monitors via DDC/CI
    extraModulePackages = with config.boot.kernelPackages; [
      ddcci-driver
    ];
    kernelModules = [ "ddcci" ];
  };

  # Subpixel layout
  fonts.fontconfig.subpixel.rgba = "rgb";

  # Give programs slightly more time to exit before killing them on shutdown
  systemd.user.services."org.gnome.Shell@" = {
    serviceConfig.TimeoutStopSec = 10;
    enableDefaultPath = false;
  };
  systemd.user.units."app-gnome-.scope" = {
    text = ''
      [Scope]
      KillMode = mixed
    '';
    overrideStrategy = "asDropin";
  };

  services = {
    desktopManager.gnome.enable = true;
    displayManager.gdm.enable = true;
    # Using KeePassXC instead
    gnome.gnome-keyring.enable = false;
    gnome.gcr-ssh-agent.enable = false;

    languagetool = {
      enable = true;
      port = 1337;
      settings = {
        fasttextBinary = "${pkgs.fasttext}/bin/fasttext";
        fasttextModel = fasttext-lid;
      };
    };

    # Enable CUPS
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    printing = {
      enable = true;
      drivers = with pkgs; [
        cups-filters
        cups-browsed
        epson-escpr2
      ];
    };

    # Logitech devices daemon (for piper)
    # ratbagd.enable = true;

    udev.packages = with pkgs; [
      solaar
    ];
  };

  # Enable sound with pipewire.
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Needed for compose under Wayland since Gnome 49
  i18n.inputMethod = {
    enable = true;
    type = "ibus";
  };

  # Qt Theme
  qt = {
    enable = true;
    style = "kvantum";
  };

  environment.sessionVariables = {
    # Workaround for external monitors not waking up after blanking
    MUTTER_DEBUG_FORCE_KMS_MODE = "simple";
    # Force Firefox to use Wayland
    MOZ_ENABLE_WAYLAND = 1;
    # Force electron apps to use Wayland
    # Disabled since chromium and thus electron do not support styli on Wayland
    #ELECTRON_OZONE_PLATFORM_HINT = "wayland";
  };

  programs.kdeconnect = {
    enable = true;
    package = pkgs.gnomeExtensions.gsconnect;
  };

  programs.dconf = {
    enable = true;
    profiles.user.databases = [
      { settings = import ./dconf.nix { inherit lib config; }; }
    ];
  };

  environment.gnome.excludePackages = (
    with pkgs;
    [
      gnome-tour
      epiphany # browser
      geary # email
    ]
  );

  programs.ssh = {
    startAgent = true;
    enableAskPassword = true;
    askPassword = "${selfPkgs.gnome-ssh-askpass4}/libexec/gnome-ssh-askpass4";
  };
}
