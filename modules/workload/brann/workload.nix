{ ... }:
let
  workloadStateVersion = "26.05";
in
{
  imports = [
    # Workload Specific
    ./users.nix
    ./service-open-webui.nix
  ];
  system.stateVersion = workloadStateVersion;
}
