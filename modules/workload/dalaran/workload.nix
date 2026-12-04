{ pkgs, ... }:
let
  workloadStateVersion = "26.05";
in
{
  # Runs inside every node of this workload. The service files are imported by
  # the node that runs them (container-<N>/container-<N>.nix), because the
  # nodes run different services.
  environment.systemPackages = with pkgs; [ openssl ];
  system.stateVersion = workloadStateVersion;
}
