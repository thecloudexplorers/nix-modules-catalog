{ ... }:
let
  workloadName = "dalaran";
  workloadService = "coturn";
  rootDomain = "raboes28.nl";
  turnHostName = "turn.${rootDomain}";
  # Host-managed secret, bind mounted by container-3.nix. It is loaded as a
  # systemd credential because the service user has no fixed uid, so it could
  # not read the root-only file itself.
  secretFile = "/tmp/${workloadName}-turn/turn-secret";
  credentialsFolder = "/run/credentials/${workloadService}.service";
in
{
  # STUN/TURN relay for Talk calls that cannot go peer to peer.
  services."${workloadService}" = {
    enable = true;
    # STUN + TURN over UDP and TCP.
    listening-port = 3478;
    # TURN over TLS/DTLS ("turns:").
    tls-listening-port = 5349;
    # Narrow relay range, so the router only needs to forward 100 ports. It
    # must match the firewall in container-3/networking-3.nix.
    min-port = 49152;
    max-port = 49252;
    lt-cred-mech = true;
    # TURN REST API: Nextcloud and the signaling server mint time-limited
    # credentials from the same shared secret.
    use-auth-secret = true;
    static-auth-secret-file = "${credentialsFolder}/turn-secret";
    realm = turnHostName;
    cert = "/var/lib/acme/${turnHostName}/fullchain.pem";
    pkey = "/var/lib/acme/${turnHostName}/key.pem";
  };

  systemd.services."${workloadService}" = {
    serviceConfig = {
      LoadCredential = [ "turn-secret:${secretFile}" ];
      # Read the ACME private key (group acme) for TLS/DTLS.
      SupplementaryGroups = [ "acme" ];
    };
  };
  # The nixpkgs coturn module opens no firewall ports itself, they are in
  # container-3/networking-3.nix.
}
