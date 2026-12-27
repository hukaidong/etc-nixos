{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.kaidong-desktop.services.dshWeb;
  host = "${lib.toLower config.networking.hostName}.local";
  stateDir = "/var/lib/dsh-web-proxy";
  runtimeDir = "/run/dsh-web-proxy";

  # Only the managed Plasma service uses this overlay. Manual dsh launches
  # and the other desktop session keep their normal token authentication.
  proxyPatch = pkgs.writeText "dsh-web-proxy.yml" ''
    - id: authentication-token
      disabled: true
    - insert:
        - id: nginx-auth
          name: '${./proxy-auth.mjs}'
          config:
            keyFile: '${runtimeDir}/proxy.key'
  '';
in
{
  config = lib.mkIf (cfg.enable && cfg.proxy.enable) {
    # The router does not provide local DNS. Advertise the desktop's .local
    # address using the workstation's existing Avahi daemon.
    services = {
      avahi.publish = {
        enable = true;
        addresses = true;
      };

      nginx = {
        enable = true;
        recommendedTlsSettings = true;
        virtualHosts.${host} = {
          onlySSL = true;
          listenAddresses = [ "0.0.0.0" ];
          sslCertificate = "${stateDir}/nginx.crt";
          sslCertificateKey = "${stateDir}/nginx.key";
          basicAuthFile = config.sops.templates."dsh-web.htpasswd".path;
          extraConfig = ''
            if ($host != ${host}) { return 421; }
            allow 127.0.0.1;
            allow ${cfg.proxy.subnet};
            deny all;
            access_log off;
            client_max_body_size 100m;
          '';
          locations."/" = {
            proxyPass = "https://127.0.0.1:3080";
            proxyWebsockets = true;
            extraConfig = ''
              proxy_ssl_verify on;
              proxy_ssl_trusted_certificate ${stateDir}/backend.crt;
              proxy_ssl_name localhost;
              proxy_set_header Host $host;
              proxy_set_header Authorization "";
              include ${runtimeDir}/proxy.conf;
              proxy_buffering off;
              proxy_read_timeout 1h;
            '';
          };
        };
      };
    };

    sops = {
      secrets.dsh-web-password-hash = { };
      templates."dsh-web.htpasswd" = {
        content = ''
          kaidong:${config.sops.placeholder.dsh-web-password-hash}
        '';
        owner = config.services.nginx.user;
        mode = "0400";
      };
    };

    systemd = {
      user.services.dsh-web.scriptArgs = lib.escapeShellArgs [
        "--patch"
        (toString proxyPatch)
        "--host"
        "127.0.0.1"
        "--port"
        "3080"
        "--public-url"
        "https://${host}/"
        "--trusted-host"
        host
        "--tls-cert"
        "${stateDir}/backend.crt"
        "--tls-key"
        "${stateDir}/backend.key"
      ];

      services = {
        dsh-web-proxy-setup = {
          description = "Prepare TLS certificates and the DSH proxy credential";
          before = [
            "nginx.service"
            "systemd-user-sessions.service"
          ];
          path = [ pkgs.openssl ];
          environment = {
            DSH_HOST = host;
            DSH_USER = "kaidong";
            NGINX_USER = config.services.nginx.user;
          };
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            StateDirectory = baseNameOf stateDir;
            StateDirectoryMode = "0711";
            RuntimeDirectory = baseNameOf runtimeDir;
            RuntimeDirectoryMode = "0711";
            RuntimeDirectoryPreserve = "yes";
          };
          script = builtins.readFile ./setup.sh;
        };

        nginx.requires = [ "dsh-web-proxy-setup.service" ];
      };
    };

    networking = {
      # Give browsers on the desktop a local route even without mDNS.
      # Other LAN devices still use the address published by Avahi.
      hosts."127.0.0.1" = [ host ];
      firewall.allowedTCPPorts = [ 443 ];
    };
  };
}
