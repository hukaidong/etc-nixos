{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Flatpak's NixOS module asserts xdg.portal.enable, which only the Plasma 6
  # session provides here, so flatpak is limited to Kaidong-Main-Desktop-Plasma.
  plasma6 = config.kaidong-desktop.desktopEnvironment.session == "plasma6";
in
{
  programs.doom-emacs = {
    enable = true;
    enableMailSupport = true;
    enableService = true;
  };

  kaidong-desktop.services = {
    davMail.enable = true;
    davMail-backup.enable = true;
    dshWeb = {
      enable = true;
      proxy = {
        enable = plasma6;
        subnet = "192.168.1.0/24";
      };
    };
  };

  services = {
    # Unfree packages prior to flatpak managed
    flatpak.enable = lib.mkIf plasma6 true;

    # Avahi can otherwise resolve our own .local name to a Docker bridge,
    # outside the subnet that the DSH proxy accepts.
    avahi.allowInterfaces = lib.mkIf plasma6 [
      "wlo1"
      "enp36s0"
      "enp43s0"
    ];

    ollama = {
      enable = true;
      package = pkgs.unstable.ollama-rocm;
    };
  };

  environment.systemPackages = lib.optional plasma6 pkgs.gnome-software;

  nixpkgs.config.rocmSupport = true;
}
