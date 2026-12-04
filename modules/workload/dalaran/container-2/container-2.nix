{ ... }:
let
  workloadName = "dalaran";
  workloadNode = 2;
  workloadService = "signaling";
  rootDomain = "raboes28.nl";
in
{
  containers = {
    "${workloadName}-${toString workloadNode}" = {
      autoStart = true;
      timeoutStartSec = "15min";
      privateUsers = "identity";
      bindMounts = {
        # Persist the signaling server state.
        "/${workloadName}-data-lib-${workloadService}" = {
          hostPath = "/mnt/ssd/${workloadName}/${toString workloadNode}/var/lib/nextcloud-spreed-signaling";
          mountPoint = "/var/lib/nextcloud-spreed-signaling";
          isReadOnly = false;
        };
        # Read the certificate issued centrally by the medivh ACME workload.
        # The signaling service is a member of the shared "acme" group (gid
        # 966, see modules/users/users/workloads/acme.nix), so no copying or
        # world readable permissions are needed here.
        "/${workloadName}-acme-${workloadService}" = {
          hostPath = "/mnt/ssd/medivh/1/var/lib/acme/talk.${rootDomain}";
          mountPoint = "/var/lib/acme/talk.${rootDomain}";
          isReadOnly = true;
        };
        # Shared secrets and keys of the signaling server, see README.md.
        "/${workloadName}-secrets-${workloadService}" = {
          hostPath = "/mnt/ssd/${workloadName}/${toString workloadNode}/secrets/signaling";
          mountPoint = "/tmp/${workloadName}-signaling";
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
            ../service-nats.nix
            ../service-signaling.nix

            # Container instance specific configurations
            ./networking-2.nix
          ];
        };
    };
  };
}
