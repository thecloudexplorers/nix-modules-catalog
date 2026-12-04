{ ... }:
let
  workloadName = "dalaran";
  workloadService = "nextcloud-spreed-signaling";
  rootDomain = "raboes28.nl";
  talkHostName = "talk.${rootDomain}";
  turnHostName = "turn.${rootDomain}";
  localNextcloudUrl = "https://nextcloud.${rootDomain}";
  # Federation peer: the other Nextcloud instance this HPB accepts clients
  # from, so federated Talk calls work. Its backend secret is the shared
  # secret of the trusted server pairing, see README.md.
  peerNextcloudUrl = "https://nextcloud.bearman.nl";
  workloadServicePort = 3478;
  natsUrl = "nats://127.0.0.1:4222";
  # Host-managed secrets, bind mounted by container-2.nix. They are loaded as
  # systemd credentials because the service user has no fixed uid, so it could
  # not read the root-only files itself.
  secretsFolder = "/tmp/${workloadName}-signaling";
  credentialsFolder = "/run/credentials/${workloadService}.service";
  secretNames = [
    "backend-secret"
    "federation-secret"
    "internalsecret"
    "session-hashkey"
    "session-blockkey"
    "turn-apikey"
    "turn-secret"
  ];
in
{
  # Talk high performance backend (HPB): replaces Talk's PHP signaling.
  # It runs in signaling-only mode (no Janus MCU), see README.md.
  services."${workloadService}" = {
    enable = true;
    # TLS terminates directly on the signaling server, there is no reverse
    # proxy in front of it (configureNginx stays off). The certificate is
    # issued by medivh.
    settings = {
      https = {
        listen = "[::]:${toString workloadServicePort}";
        certificate = "/var/lib/acme/${talkHostName}/fullchain.pem";
        key = "/var/lib/acme/${talkHostName}/key.pem";
      };
      nats.url = [ natsUrl ];
      clients.internalsecretFile = "${credentialsFolder}/internalsecret";
      sessions.hashkeyFile = "${credentialsFolder}/session-hashkey";
      sessions.blockkeyFile = "${credentialsFolder}/session-blockkey";
      # TURN servers handed to clients. Credentials are minted from the secret
      # shared with coturn (dalaran-3).
      turn = {
        servers = [
          "turn:${turnHostName}:3478?transport=udp"
          "turn:${turnHostName}:3478?transport=tcp"
          "turns:${turnHostName}:5349?transport=tcp"
        ];
        secretFile = "${credentialsFolder}/turn-secret";
        # The module requires an API key when TURN servers are set. It is only
        # used by an MCU, which is not enabled here.
        apikeyFile = "${credentialsFolder}/turn-apikey";
      };
    };
    backends = {
      # Secret equals the one given to `occ talk:signaling:add` in dalaran-1.
      local = {
        urls = [ localNextcloudUrl ];
        secretFile = "${credentialsFolder}/backend-secret";
      };
      # Secret equals oc_trusted_servers.shared_secret of the peer, set to the
      # same value on both instances.
      peer = {
        urls = [ peerNextcloudUrl ];
        secretFile = "${credentialsFolder}/federation-secret";
      };
    };
  };

  systemd.services."${workloadService}" = {
    serviceConfig = {
      LoadCredential = map (name: "${name}:${secretsFolder}/${name}") secretNames;
      # Read the ACME private key (group acme) for the TLS listener.
      SupplementaryGroups = [ "acme" ];
    };
  };
}
