{
  pkgs,
  config,
  lib,
  ...
}:

{
  imports = [
    # ../modules/rclone.nix
    ../modules/alacritty.nix
    # ../modules/appearance.nix
    ../modules/vscode.nix
    ../modules/firefox.nix
    ../modules/ghostty.nix
    ../modules/stylix.nix
  ];

  # targets.genericLinux.enable is intentionally NOT set here.
  # NixOS already handles XDG_DATA_DIRS, fontconfig, and locale natively.
  # Setting it on NixOS would cause conflicts with the system environment.

  home.packages = [
    pkgs.sassc
    pkgs.gnome-themes-extra
    pkgs.stremio-linux-shell
    pkgs.gnomeExtensions.rounded-window-corners-reborn
    pkgs.discord
    pkgs.libreoffice
    pkgs.openssl
    pkgs.ente-cli
    pkgs.signal-desktop
    pkgs.gnomeExtensions.caffeine
  ];

  dconf.settings = {
    "org/gnome/shell" = {
      disable-extension-version-validation = true;
    };
  };

  xdg.terminal-exec = {
    enable = true;
    settings = {
      default = [ "com.mitchellh.ghostty.desktop" ];
    };
  };

  services.remmina = {
    enable = true;
    # Automatically associates Remmina with .rdp MIME types
    addRdpMimeTypeAssoc = true;

    # Manages the background systemd service so it starts minimized in your system tray
    systemdService = {
      enable = true;
      startupFlags = [ "--icon" ];
    };
  };
}
