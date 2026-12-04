{ ... }:
let
  rootDomain = "raboes28.nl";
  workloadName = "norgannon";
  workloadNode = 1;
  workloadDomain = "${workloadName}.${rootDomain}";
in
{
  systemd.tmpfiles.rules = [
    # Holds searx.env with the SearXNG secret key (SEARX_SECRET_KEY). Populated
    # manually, see the norgannon README. systemd reads it as root, so no other
    # user needs access. SearXNG itself keeps no state on disk.
    "d /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/searx 0700 root root -"
    "z /mnt/ssd/${workloadName}/${toString workloadNode}/secrets/searx 0700 root root -"
    # The ACME workload (medivh) writes the certificate here. Creating the
    # directory up front lets norgannon-1 start before the first certificate has
    # been issued: the bind mount fails to start the container otherwise. The
    # owner is the shared acme uid/gid (966), like the rest of the ACME data.
    "d /mnt/ssd/medivh/1/var/lib/acme/${workloadDomain} 0750 966 966 -"
    "z /mnt/ssd/medivh/1/var/lib/acme/${workloadDomain} 0750 966 966 -"
  ];
}
