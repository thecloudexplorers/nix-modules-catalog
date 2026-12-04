{ ... }:
let
  rootDomain = "raboes28.nl";
  workloadName = "norgannon";
  workloadService = "searx";
  workloadServiceBindAddress = "127.0.0.1";
  workloadServicePort = 8888;
  workloadDomain = "${workloadName}.${rootDomain}";
  workloadUrl = "https://${workloadDomain}";
  proxyPort = 443;
  proxyListeners = [
    {
      addr = "0.0.0.0";
      port = proxyPort;
      ssl = true;
    }
    {
      addr = "[::]";
      port = proxyPort;
      ssl = true;
    }
  ];
  proxyPass = "http://${workloadServiceBindAddress}:${toString workloadServicePort}";
in
{
  users.users.nginx.extraGroups = [ "acme" ];

  services = {
    "${workloadService}" = {
      enable = true;
      openFirewall = false;
      # Holds SEARX_SECRET_KEY, outside the Nix store. See the norgannon README.
      environmentFile = "/tmp/${workloadName}-${workloadService}/searx.env";
      settings = {
        # Start from the SearXNG defaults and only override what is below.
        use_default_settings = true;
        server = {
          # Only the local nginx talks to SearXNG; it adds TLS.
          bind_address = workloadServiceBindAddress;
          port = workloadServicePort;
          base_url = "${workloadUrl}/";
          # Substituted from the environment file by the module.
          secret_key = "$SEARX_SECRET_KEY";
          # Used by the household only, behind the LAN/VPN. The bot limiter
          # needs Valkey and would block Open WebUI, which makes many queries.
          limiter = false;
          public_instance = false;
        };
        # Open WebUI asks for JSON results, which SearXNG does not serve
        # unless it is enabled here.
        search.formats = [
          "html"
          "json"
        ];
        # Engines are merged by name into the defaults. Brave, DuckDuckGo,
        # Startpage, Qwant and Yahoo rate-limit, CAPTCHA or deny the home IP, so
        # they are switched off and engines that tolerate it are switched on.
        engines =
          map
            (name: {
              inherit name;
              disabled = true;
            })
            [
              "brave"
              "duckduckgo"
              "startpage"
              "qwant"
              "yahoo"
            ]
          ++
            map
              (name: {
                inherit name;
                disabled = false;
              })
              [
                "mojeek"
                "bing"
                "wikipedia"
                "google"
              ];
      };
    };

    nginx = {
      enable = true;
      user = "nginx";
      group = "nginx";
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      enableReload = true;
      serverTokens = false;
      virtualHosts = {
        "default" = {
          serverName = "localhost";
          default = true;
          forceSSL = true;
          sslCertificate = "/var/lib/acme/${workloadDomain}/fullchain.pem";
          sslCertificateKey = "/var/lib/acme/${workloadDomain}/key.pem";
          locations."/".return = "444";
          listen = proxyListeners;
        };
        "${workloadDomain}" = {
          serverName = workloadDomain;
          forceSSL = true;
          sslCertificate = "/var/lib/acme/${workloadDomain}/fullchain.pem";
          sslCertificateKey = "/var/lib/acme/${workloadDomain}/key.pem";
          locations."/".proxyPass = proxyPass;
          listen = proxyListeners;
        };
      };
    };
  };

  # The read-only certificate is shared with medivh's ACME container.
  systemd.services.nginx.serviceConfig.SupplementaryGroups = [ "acme" ];
}
