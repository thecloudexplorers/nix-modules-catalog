{
  config,
  lib,
  pkgs,
  ...
}:

# This module deploys a Forgejo git forge served over TLS behind a reverse
# proxy (Caddy or nginx, selectable via `reverseProxy.engine`). Every knob
# has a common-sense default — the regular Forgejo/nixpkgs standard values —
# except the public domain name, which is a required option so consumers
# always set it deliberately.
#
# Contract:
# Consumers import this module and only set the options declared below,
# e.g.:
#
#   tce.modules.forgejo = {
#     domain = "forge.example.com";
#     appName = "Forgejo [Example]";
#     appSlogan = "Our own forge.";
#   };
#
# TLS certificates are expected at the ACME convention
# /var/lib/acme/<domain>/{cert.pem,key.pem}; override `tls.certFile` and
# `tls.keyFile` if your ACME setup stores them elsewhere.

let
  cfg = config.tce.modules.forgejo;

  # Derived values: options left at `null` fall back to the conventional
  # locations derived from `domain` and `stateDir`.
  customDir =
    if cfg.customDir == null then "${cfg.stateDir}/custom" else cfg.customDir;
  appDataPath =
    if cfg.appDataPath == null then "${cfg.stateDir}/data" else cfg.appDataPath;
  repositoryRoot =
    if cfg.repositoryRoot == null then "${cfg.stateDir}/repositories" else cfg.repositoryRoot;
  tlsCertFile =
    if cfg.tls.certFile == null then "/var/lib/acme/${cfg.domain}/cert.pem" else cfg.tls.certFile;
  tlsKeyFile =
    if cfg.tls.keyFile == null then "/var/lib/acme/${cfg.domain}/key.pem" else cfg.tls.keyFile;
  signingKeyFile =
    if cfg.signing.keyFile == null then "${cfg.stateDir}/.signing/signing.pub" else cfg.signing.keyFile;
  signingName =
    if cfg.signing.name == null then "${cfg.domain} [Instance]" else cfg.signing.name;
  signingEmail =
    if cfg.signing.email == null then "noreply@${cfg.domain}" else cfg.signing.email;
  noReplyAddress =
    if cfg.noReplyAddress == null then "noreply@${cfg.domain}" else cfg.noReplyAddress;
  logRootPath =
    if cfg.log.rootPath == null then "${cfg.stateDir}/log" else cfg.log.rootPath;
  upstreamAddress =
    if cfg.reverseProxy.upstreamAddress == null then cfg.httpAddr else cfg.reverseProxy.upstreamAddress;
in
{
  options.tce.modules.forgejo = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the Forgejo git forge module.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.forgejo-lts;
      description = ''
        Forgejo package to deploy. Defaults to the LTS package
        (`pkgs.forgejo-lts`), which receives critical bugfixes and security
        fixes for about 15 months and no breaking changes within the major
        version — recommended for production instances. Set this to
        `pkgs.forgejo` (or another version) to run the latest stable release
        instead; note that each non-LTS major is supported for only about
        three months and may contain breaking changes, so read the release
        notes before switching.
      '';
    };

    domain = lib.mkOption {
      type = lib.types.str;
      example = "forge.example.com";
      description = ''
        Public fully-qualified domain name of this Forgejo instance.
        Required: used for the server domain, the public root URL, the
        default TLS certificate paths and the default no-reply address.
      '';
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "forgejo";
      description = "User account under which Forgejo runs.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "forgejo";
      description = "Group under which Forgejo runs.";
    };

    stateDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/forgejo";
      description = "Forgejo data directory.";
    };

    customDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Base directory for custom templates and runtime secrets.
        Defaults to `<stateDir>/custom`.
      '';
    };

    appDataPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Path of the Forgejo application data (LFS objects, avatars, ...).
        Defaults to `<stateDir>/data`.
      '';
    };

    repositoryRoot = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Path to the git repositories. Defaults to `<stateDir>/repositories`.
      '';
    };

    protocol = lib.mkOption {
      type = lib.types.enum [
        "http"
        "https"
      ];
      default = "https";
      description = "Protocol Forgejo itself listens with.";
    };

    httpAddr = lib.mkOption {
      type = lib.types.str;
      default = "0.0.0.0";
      description = "Address Forgejo listens on.";
    };

    httpPort = lib.mkOption {
      type = lib.types.port;
      default = 3000;
      description = "Port Forgejo listens on.";
    };

    sshPort = lib.mkOption {
      type = lib.types.port;
      default = 22;
      description = "Port of the built-in Forgejo SSH server (clone URLs).";
    };

    startSshServer = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run Forgejo's built-in SSH server for git over SSH.";
    };

    appName = lib.mkOption {
      type = lib.types.str;
      default = "Forgejo";
      description = "Display name of the instance (APP_NAME).";
    };

    appSlogan = lib.mkOption {
      type = lib.types.str;
      default = "Beyond coding. We forge.";
      description = "Slogan of the instance (APP_SLOGAN).";
    };

    runMode = lib.mkOption {
      type = lib.types.enum [
        "prod"
        "dev"
        "test"
      ];
      default = "prod";
      description = "Forgejo run mode (RUN_MODE).";
    };

    useWizard = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use Forgejo's built-in installation wizard instead of the declarative config.";
    };

    lfsEnable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable Git Large File Storage support.";
    };

    cookieSecure = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Set the Secure attribute on session cookies (COOKIE_SECURE).";
    };

    tls = {
      certFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          TLS certificate served by Forgejo and the reverse proxy.
          Defaults to `/var/lib/acme/<domain>/cert.pem`.
        '';
      };

      keyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          TLS private key served by Forgejo and the reverse proxy.
          Defaults to `/var/lib/acme/<domain>/key.pem`.
        '';
      };
    };

    database = {
      type = lib.mkOption {
        type = lib.types.enum [
          "sqlite3"
          "mysql"
          "postgres"
        ];
        default = "sqlite3";
        description = "Database engine to use.";
      };

      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Database host address.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 5432;
        description = "Database host port.";
      };

      name = lib.mkOption {
        type = lib.types.str;
        default = "forgejo";
        description = "Database name.";
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = "forgejo";
        description = "Database user.";
      };

      passwordFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          File containing the password for the database user, e.g. a path
          provided by a secrets manager such as agenix.
        '';
      };

      createDatabase = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Create a local database automatically. Set to false when using an
          externally managed database.
        '';
      };

      sslMode = lib.mkOption {
        type = lib.types.str;
        default = "disable";
        description = "SSL mode for mysql/postgres database connections (SSL_MODE).";
      };

      logSql = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Log all SQL queries (LOG_SQL).";
      };

      autoMigration = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run database migrations automatically (AUTO_MIGRATION).";
      };
    };

    signing = {
      keyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = ''
          SSH public key used for signing instance commits (without the
          .pub suffix in the actual key path). Defaults to
          `<stateDir>/.signing/signing.pub`.
        '';
      };

      name = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Name used for automatic commit signing. Defaults to
          `<domain> [Instance]`.
        '';
      };

      email = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          E-mail used for automatic commit signing. Defaults to
          `noreply@<domain>`.
        '';
      };
    };

    noReplyAddress = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        No-reply address used for notification e-mails (NO_REPLY_ADDRESS).
        Defaults to `noreply@<domain>`.
      '';
    };

    log = {
      mode = lib.mkOption {
        type = lib.types.str;
        default = "console";
        description = "Log output mode (MODE).";
      };

      level = lib.mkOption {
        type = lib.types.enum [
          "Trace"
          "Debug"
          "Info"
          "Warn"
          "Error"
          "Critical"
        ];
        default = "Info";
        description = "General log level (LEVEL).";
      };

      rootPath = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Root path for log files (ROOT_PATH). Defaults to `<stateDir>/log`.
        '';
      };
    };

    security = {
      installLock = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Lock the installation settings (INSTALL_LOCK).";
      };

      passwordHashAlgo = lib.mkOption {
        type = lib.types.str;
        default = "pbkdf2";
        description = "Password hash algorithm (PASSWORD_HASH_ALGO).";
      };
    };

    service = {
      disableRegistration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Disable user self-registration (DISABLE_REGISTRATION).";
      };

      allowOnlyExternalRegistration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Only allow registration via external auth (ALLOW_ONLY_EXTERNAL_REGISTRATION).";
      };

      registerEmailConfirm = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Require e-mail confirmation on registration (REGISTER_EMAIL_CONFIRM).";
      };

      enableNotifyMail = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable notification e-mails (ENABLE_NOTIFY_MAIL).";
      };

      enableCaptcha = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable CAPTCHA on registration (ENABLE_CAPTCHA).";
      };

      requireSigninView = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Require sign-in to view any page (REQUIRE_SIGNIN_VIEW).";
      };

      defaultKeepEmailPrivate = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Keep e-mail addresses private by default (DEFAULT_KEEP_EMAIL_PRIVATE).";
      };

      defaultAllowCreateOrganization = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Allow users to create organizations by default (DEFAULT_ALLOW_CREATE_ORGANIZATION).";
      };

      defaultEnableTimetracking = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable time tracking by default (DEFAULT_ENABLE_TIMETRACKING).";
      };

      enableInternalSignin = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable Forgejo's internal sign-in form (ENABLE_INTERNAL_SIGNIN).";
      };

      enableBasicAuthentication = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable HTTP basic authentication (ENABLE_BASIC_AUTHENTICATION).";
      };

      requireExternalRegistrationPassword = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Require a password when registering via external auth (REQUIRE_EXTERNAL_REGISTRATION_PASSWORD).";
      };
    };

    openid = {
      enableSignin = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable OpenID sign-in (ENABLE_OPENID_SIGNIN).";
      };

      enableSignup = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable OpenID sign-up (ENABLE_OPENID_SIGNUP).";
      };
    };

    oauth2 = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable OAuth2 (oauth2.ENABLED).";
      };

      accountLinking = lib.mkOption {
        type = lib.types.str;
        default = "login";
        description = "OAuth2 account linking behaviour (ACCOUNT_LINKING).";
      };

      enableAutoRegistration = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Auto-register users on first OAuth2 login (ENABLE_AUTO_REGISTRATION).";
      };

      username = lib.mkOption {
        type = lib.types.str;
        default = "nickname";
        description = "Attribute used as username on OAuth2 auto-registration (USERNAME).";
      };
    };

    actions = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable Forgejo Actions (CI) (actions.ENABLED).";
      };

      defaultActionsUrl = lib.mkOption {
        type = lib.types.str;
        default = "github";
        description = "Default actions URL source (DEFAULT_ACTIONS_URL).";
      };
    };

    reverseProxy = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Serve the instance through a reverse proxy with TLS.";
      };

      engine = lib.mkOption {
        type = lib.types.enum [
          "caddy"
          "nginx"
        ];
        default = "caddy";
        description = ''
          Reverse proxy engine to use: Caddy (`services.caddy`) or nginx
          (`services.nginx`). Both get an equivalent TLS virtual host that
          forwards to the Forgejo backend.
        '';
      };

      name = lib.mkOption {
        type = lib.types.str;
        default = "forgejo";
        description = "Attribute name of the virtual host in the selected reverse proxy.";
      };

      listenAddresses = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "0.0.0.0"
          "::"
        ];
        description = "Addresses the reverse proxy listens on.";
      };

      httpsPort = lib.mkOption {
        type = lib.types.port;
        default = 443;
        description = "TLS port the reverse proxy listens on.";
      };

      upstreamAddress = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Address the reverse proxy forwards to. Defaults to `httpAddr`.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    services.forgejo = {
      enable = true;
      package = cfg.package;
      user = cfg.user;
      group = cfg.group;
      stateDir = cfg.stateDir;
      customDir = customDir;
      repositoryRoot = repositoryRoot;
      useWizard = cfg.useWizard;
      lfs = {
        enable = cfg.lfsEnable;
        contentDir = "${appDataPath}/lfs";
      };
      database = {
        type = cfg.database.type;
        host = cfg.database.host;
        port = cfg.database.port;
        name = cfg.database.name;
        user = cfg.database.user;
        passwordFile = cfg.database.passwordFile;
        createDatabase = cfg.database.createDatabase;
      };
      settings = {
        DEFAULT = {
          APP_NAME = cfg.appName;
          APP_SLOGAN = cfg.appSlogan;
          RUN_MODE = cfg.runMode;
        };
        server = {
          DOMAIN = cfg.domain;
          HTTP_ADDR = cfg.httpAddr;
          HTTP_PORT = cfg.httpPort;
          PROTOCOL = cfg.protocol;
          ROOT_URL = "${cfg.protocol}://${cfg.domain}/";
          LOCAL_ROOT_URL = "${cfg.protocol}://${cfg.httpAddr}:${toString cfg.httpPort}/";
          CERT_FILE = tlsCertFile;
          KEY_FILE = tlsKeyFile;
          DISABLE_SSH = !cfg.startSshServer;
          START_SSH_SERVER = cfg.startSshServer;
          SSH_PORT = cfg.sshPort;
          APP_DATA_PATH = appDataPath;
          STATIC_ROOT_PATH = config.services.forgejo.package.data;
        };
        database = {
          SSL_MODE = lib.mkIf (cfg.database.type != "sqlite3") (
            lib.mkForce cfg.database.sslMode
          );
          LOG_SQL = if cfg.database.logSql then "true" else "false";
          AUTO_MIGRATION = cfg.database.autoMigration;
        };
        service = {
          DISABLE_REGISTRATION = cfg.service.disableRegistration;
          ALLOW_ONLY_EXTERNAL_REGISTRATION = cfg.service.allowOnlyExternalRegistration;
          REGISTER_EMAIL_CONFIRM = cfg.service.registerEmailConfirm;
          ENABLE_NOTIFY_MAIL = cfg.service.enableNotifyMail;
          ENABLE_CAPTCHA = cfg.service.enableCaptcha;
          REQUIRE_SIGNIN_VIEW = cfg.service.requireSigninView;
          DEFAULT_KEEP_EMAIL_PRIVATE = cfg.service.defaultKeepEmailPrivate;
          DEFAULT_ALLOW_CREATE_ORGANIZATION = cfg.service.defaultAllowCreateOrganization;
          DEFAULT_ENABLE_TIMETRACKING = cfg.service.defaultEnableTimetracking;
          NO_REPLY_ADDRESS = noReplyAddress;
          ENABLE_INTERNAL_SIGNIN = cfg.service.enableInternalSignin;
          ENABLE_BASIC_AUTHENTICATION = cfg.service.enableBasicAuthentication;
          REQUIRE_EXTERNAL_REGISTRATION_PASSWORD = cfg.service.requireExternalRegistrationPassword;
        };
        openid = {
          ENABLE_OPENID_SIGNIN = cfg.openid.enableSignin;
          ENABLE_OPENID_SIGNUP = cfg.openid.enableSignup;
        };
        oauth2.ENABLED = cfg.oauth2.enable;
        oauth2_client = {
          ACCOUNT_LINKING = cfg.oauth2.accountLinking;
          ENABLE_AUTO_REGISTRATION = cfg.oauth2.enableAutoRegistration;
          USERNAME = cfg.oauth2.username;
        };
        actions = {
          ENABLED = cfg.actions.enable;
          DEFAULT_ACTIONS_URL = cfg.actions.defaultActionsUrl;
        };
        log = {
          MODE = cfg.log.mode;
          LEVEL = cfg.log.level;
          ROOT_PATH = logRootPath;
        };
        security = {
          INSTALL_LOCK = cfg.security.installLock;
          SECRET_KEY = "${customDir}/conf/secret_key";
          INTERNAL_TOKEN = "${customDir}/conf/internal_token";
          PASSWORD_HASH_ALGO = cfg.security.passwordHashAlgo;
        };
        "repository.signing" = {
          FORMAT = "ssh";
          SIGNING_KEY = signingKeyFile;
          SIGNING_NAME = signingName;
          SIGNING_EMAIL = signingEmail;
        };
        session.COOKIE_SECURE = cfg.cookieSecure;
      };
    };

    services.caddy =
      lib.mkIf (cfg.reverseProxy.enable && cfg.reverseProxy.engine == "caddy")
        {
          enable = lib.mkDefault true;
          httpsPort = lib.mkDefault cfg.reverseProxy.httpsPort;
          virtualHosts."${cfg.reverseProxy.name}" =
            let
              general-config = ''
                encode gzip
              '';
              reverse-proxy-config = ''
                header_up Host {host}
                header_up X-Real-IP {remote_host}
              '';
              security-headers = ''
                header Strict-Transport-Security "max-age=31536000; includeSubDomains"
              '';
            in
            {
              hostName = cfg.domain;
              listenAddresses = cfg.reverseProxy.listenAddresses;
              extraConfig = ''
                ${general-config}
                ${security-headers}
                tls ${tlsCertFile} ${tlsKeyFile}
                reverse_proxy ${upstreamAddress}:${toString cfg.httpPort} {
                  transport http {
                    tls
                    tls_insecure_skip_verify
                  }
                  ${reverse-proxy-config}
                }
              '';
            };
        };

    services.nginx =
      lib.mkIf (cfg.reverseProxy.enable && cfg.reverseProxy.engine == "nginx")
        {
          enable = lib.mkDefault true;
          recommendedGzipSettings = lib.mkDefault true;
          recommendedProxySettings = lib.mkDefault true;
          recommendedTlsSettings = lib.mkDefault true;
          virtualHosts."${cfg.reverseProxy.name}" = {
            serverName = cfg.domain;
            http2 = true;
            http3 = true;
            sslCertificate = tlsCertFile;
            sslCertificateKey = tlsKeyFile;
            listen = map (addr: {
              # nginx expects IPv6 listen addresses in brackets.
              addr = if lib.hasInfix ":" addr then "[${addr}]" else addr;
              port = cfg.reverseProxy.httpsPort;
              ssl = true;
            }) cfg.reverseProxy.listenAddresses;
            locations."/" = {
              proxyPass = "https://${upstreamAddress}:${toString cfg.httpPort}";
              proxyWebsockets = true;
              extraConfig = ''
                # The Forgejo backend serves TLS with a certificate the
                # proxy does not need to verify.
                proxy_ssl_verify off;
                add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
              '';
            };
          };
        };
  };
}
