{ ... }:
let
  workloadStateVersion = "26.05";
in
{
  imports = [
    # Workload Specific
    ./service-searx.nix
  ];
  system.stateVersion = workloadStateVersion;
}
