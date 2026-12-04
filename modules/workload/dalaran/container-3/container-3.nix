{ ... }:
let
  workloadName = "dalaran";
  workloadNode = 3;
  workloadService = "turn";
  rootDomain = "raboes28.nl";
in
{
  containers = {
    "${workloadName}-${toString workloadNode}" = {
      autoStart = true;
      timeoutStartSec = "15min";
      privateUsers = "identity";
      bindMounts = {
        # Read the certificate issued centrally by the medivh ACME workload.
        # coturn is a member of the shared "acme" group (gid 966, see
        # modules/users/users/workloads/acme.nix), so no copying or world
        # readable permissions are needed here.
        "/${workloadName}-acme-${workloadService}" = {
          hostPath = "/mnt/ssd/medivh/1/var/lib/acme/turn.${rootDomain}";
          mountPoint = "/var/lib/acme/turn.${rootDomain}";
          isReadOnly = true;
        };
        # Shared TURN REST API secret, see README.md.
        "/${workloadName}-secrets-${workloadService}" = {
          hostPath = "/mnt/ssd/${workloadName}/${toString workloadNode}/secrets/turn";
          mountPoint = "/tmp/${workloadName}-turn";
          isReadOnly = true;
        };
      };
      privateNetwork = true;
      hostBridge = "br0";
      config =
        { ... }:
        {
          imports = [
            # Profiles
            ../../../computer/profile/container.nix

            # Workload specific configurations
            ../workload.nix
            ../service-coturn.nix

            # Container instance specific configurations
            ./networking-3.nix
          ];
        };
    };
  };
}
