{ pkgs, ... }:
{
  kaidong-desktop.programs.emacs = {
    enable = true;
    enableMailSupport = true;
    enableService = true;
  };

  kaidong-desktop.services = {
    davMail.enable = true;
    davMail-backup.enable = true;
    dshWeb.enable = true;
  };

  # Unfree packages prior to flatpak managed
  services.flatpak.enable = true;
  environment.systemPackages = [ pkgs.gnome-software ];

  services.ollama.enable = true;
  services.ollama.package = pkgs.unstable.ollama-rocm;

  nixpkgs.config.rocmSupport = true;
}
