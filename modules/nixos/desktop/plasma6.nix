{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.kaidong-desktop.desktopEnvironment.plasma6;
in
{
  options.kaidong-desktop.desktopEnvironment.plasma6 = {
    enable = lib.mkEnableOption "Plasma 6 with Wayland";
  };

  config = lib.mkIf cfg.enable {
    services = {
      desktopManager.plasma6.enable = true;

      displayManager.sddm = {
        enable = true;
        wayland.enable = true;
      };
      displayManager.defaultSession = "plasma";
    };

    # Wayland-specific settings for Electron apps
    environment.sessionVariables = {
      NIXOS_OZONE_WL = "1";
    };

    environment.systemPackages = with pkgs; [
      aha # Required by Info Center
      kdePackages.gwenview
    ];

    # Open images in Gwenview. The i3 sessions ship feh, which is absent here.
    # A user's ~/.config/mimeapps.list still overrides these defaults.
    xdg.mime.defaultApplications = lib.genAttrs [
      "image/avif"
      "image/bmp"
      "image/gif"
      "image/heif"
      "image/jpeg"
      "image/jxl"
      "image/png"
      "image/svg+xml"
      "image/svg+xml-compressed"
      "image/tiff"
      "image/webp"
      "image/x-icns"
      "image/x-ico"
      "image/x-portable-bitmap"
      "image/x-portable-graymap"
      "image/x-portable-pixmap"
      "image/x-tga"
      "image/x-webp"
      "image/x-xbitmap"
      "image/x-xpixmap"
    ] (_: "org.kde.gwenview.desktop");
  };
}
