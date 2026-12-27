{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.kaidong-desktop.services.dshWeb;
in
{
  imports = [ ./dsh/proxy.nix ];

  options.kaidong-desktop.services.dshWeb = {
    enable = lib.mkEnableOption "the DeepSeek Harness Web UI service (`dsh web`)";
    proxy = {
      enable = lib.mkEnableOption "LAN access to DSH through nginx with HTTPS and password authentication";
      subnet = lib.mkOption {
        type = lib.types.strMatching "[0-9.]+/[0-9]+";
        description = "IPv4 subnet allowed to reach the DSH proxy, in CIDR notation.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services.dsh-web = {
      description = "DeepSeek Harness Web UI (dsh web)";
      after = [ "network.target" ];
      wantedBy = [ "default.target" ];
      unitConfig.ConditionUser = "kaidong";

      # The agent needs the user's toolchain. The proxy supplies additional
      # DSH flags through scriptArgs only on hosts that enable it.
      script = ''
        export PATH="${config.home-manager.users.kaidong.home.profileDirectory}/bin''${PATH:+:$PATH}"
        exec ${pkgs.ai-tools.dsh}/bin/dsh web "$@" --no-open
      '';
      serviceConfig = {
        Type = "simple";
        Restart = "on-failure";
        RestartSec = "5s";
        Environment = [
          "DSH_HOME=/home/kaidong/.dsh"
          "PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin"
        ];
      };
    };
  };
}
