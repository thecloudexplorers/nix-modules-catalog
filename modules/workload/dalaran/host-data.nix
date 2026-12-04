{ ... }:
let
  rootDomain = "raboes28.nl";
  workloadName = "dalaran";
  workloadNode = 1;
  # Talk high performance backend (HPB): signaling + NATS and TURN run in their
  # own nodes, see README.md.
  signalingNode = 2;
  turnNode = 3;
  talkDomain = "talk.${rootDomain}";
  turnDomain = "turn.${rootDomain}";
in
{
  systemd.tmpfiles.rules = [
    # Persist the Nextcloud home directory on the SSD-backed volume.
    # The bind-mounted paths must match the nextcloud user inside the container,
    # otherwise the setup service sees an unsafe owner transition on /data.
    "d /mnt/ssd/${workloadName}/${toString workloadNode}/var/lib/nextcloud 0750 nextcloud nextcloud -"
    "z /mnt/ssd/${workloadName}/${toString workloadNode}/var/lib/nextcloud 0750 nextcloud nextcloud -"
    # Store the Nextcloud user data on the larger data volume.
    "d /mnt/zdata/${workloadName}/${toString workloadNode}/var/lib/nextcloud/data 0750 nextcloud nextcloud -"
    "z /mnt/zdata/${workloadName}/${toString workloadNode}/var/lib/nextcloud/data 0750 nextcloud nextcloud -"
    "d /mnt/zdata/${workloadName}/${toString workloadNode}/var/lib/nextcloud/data/config 0750 nextcloud nextcloud -"
    "z /mnt/zdata/${workloadName}/${toString workloadNode}/var/lib/nextcloud/data/config 0750 nextcloud nextcloud -"
    # Bootstrap the initial admin password from a host-managed secret.
    "d /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/admin 0700 root root -"
    "z /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/admin 0700 root root -"
    # Holds the Kanidm OAuth2 client secret for the Nextcloud "user_oidc"
    # provider. Populated manually, see docs/nextcloud-kanidm-sso.md.
    "d /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/oidc 0700 root root -"
    "z /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/oidc 0700 root root -"
    # Holds the Talk HPB secrets Nextcloud needs to register the HPB with occ
    # (backend-secret, turn-secret). Populated manually, see README.md.
    "d /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/hpb 0700 root root -"
    "z /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/hpb 0700 root root -"

    # Signaling server state (the generated server.conf lives here). Its
    # service user has no fixed uid, so the host only creates the directory;
    # the container's own tmpfiles rule hands it to the service user.
    "d /mnt/ssd/${workloadName}/${toString signalingNode}/var/lib/nextcloud-spreed-signaling 0755 root root -"
    # Holds the signaling server secrets, see README.md.
    "d /mnt/ssd/${workloadName}/${toString signalingNode}/secrets/signaling 0700 root root -"
    "z /mnt/ssd/${workloadName}/${toString signalingNode}/secrets/signaling 0700 root root -"
    # Holds the TURN shared secret, see README.md.
    "d /mnt/ssd/${workloadName}/${toString turnNode}/secrets/turn 0700 root root -"
    "z /mnt/ssd/${workloadName}/${toString turnNode}/secrets/turn 0700 root root -"

    # The ACME workload (medivh) writes the talk and turn certificates here.
    # Creating the directories up front lets the nodes start before the first
    # certificate has been issued: the bind mount fails to start the container
    # otherwise. The owner is the shared acme uid/gid (966), like the rest of
    # the ACME data.
    "d /mnt/ssd/medivh/1/var/lib/acme/${talkDomain} 0750 966 966 -"
    "z /mnt/ssd/medivh/1/var/lib/acme/${talkDomain} 0750 966 966 -"
    "d /mnt/ssd/medivh/1/var/lib/acme/${turnDomain} 0750 966 966 -"
    "z /mnt/ssd/medivh/1/var/lib/acme/${turnDomain} 0750 966 966 -"
  ];
}
