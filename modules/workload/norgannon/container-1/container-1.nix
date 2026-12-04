{ ... }:
let
  rootDomain = "raboes28.nl";
  workloadName = "norgannon";
  workloadNode = 1;
  workloadService = "searx";
  workloadDomain = "${workloadName}.${rootDomain}";
in
{
  containers = {
    "${workloadName}-${toString workloadNode}" = {
      autoStart = true;
      privateUsers = "identity";
      bindMounts = {
        # The SearXNG secret key, read as an environment file by systemd.
        "/${workloadName}-secrets-${workloadService}" = {
          hostPath = "/mnt/ssd/${workloadName}/${toString workloadNode}/secrets/${workloadService}";
          mountPoint = "/tmp/${workloadName}-${workloadService}";
          isReadOnly = true;
        };
        # Use the centrally managed certificate for the HTTPS proxy.
        "/${workloadName}-acme-${workloadService}" = {
          hostPath = "/mnt/ssd/medivh/1/var/lib/acme/${workloadDomain}";
          mountPoint = "/var/lib/acme/${workloadDomain}";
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

            # Container instance specific configurations
            ./networking-1.nix
          ];
        };
    };
  };
}
