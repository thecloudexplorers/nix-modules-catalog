{ ... }:
let
  rootDomain = "raboes28.nl";
  workloadName = "brann";
  workloadNode = 1;
  workloadService = "open-webui";
  workloadDomain = "brann.${rootDomain}";
in
{
  systemd.tmpfiles.rules = [
    # Open WebUI state: the SQLite database (users, chats), uploads and the
    # secret key that signs login sessions, so nobody but the service needs
    # access. 568 is the static uid/gid of the open-webui user in users.nix. It
    # has to be static: tmpfiles resets the owner of this directory whenever it
    # reruns (for example on a switch), which broke the database when the
    # service ran as a DynamicUser.
    "d /mnt/ssd/${workloadName}/${toString workloadNode}/var/lib/${workloadService} 0700 568 568 -"
    # Hand over files created earlier by the DynamicUser (a different uid).
    # Only the owner is touched, the modes inside are left alone.
    "Z /mnt/ssd/${workloadName}/${toString workloadNode}/var/lib/${workloadService} - 568 568 -"
    # The ACME workload (medivh) writes the certificate here. Creating the
    # directory up front lets brann-1 start before the first certificate has
    # been issued: the bind mount fails to start the container otherwise. The
    # owner is the shared acme uid/gid (966), like the rest of the ACME data.
    "d /mnt/ssd/medivh/1/var/lib/acme/${workloadDomain} 0750 966 966 -"
    "z /mnt/ssd/medivh/1/var/lib/acme/${workloadDomain} 0750 966 966 -"
  ];
}
