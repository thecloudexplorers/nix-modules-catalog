{ lib, ... }:
let
  workloadName = "norgannon";
  workloadNode = 1;
  computerId = "0dd73f82";
  computerName = "lxc-${workloadName}-${toString workloadNode}";
  ethernetInterfaceName = "eth0";
  # Reserve this address on the router so the search endpoint remains stable.
  ethernetInterfaceMacAddress = "02:68:f1:cb:fd:3b";
  workloadTCPPorts = [ 443 ];
in
{
  networking = {
    hostId = computerId;
    hostName = computerName;
    enableIPv6 = lib.mkForce true;
    interfaces = {
      "${ethernetInterfaceName}" = {
        name = ethernetInterfaceName;
        macAddress = ethernetInterfaceMacAddress;
        useDHCP = lib.mkForce true;
        tempAddress = "disabled";
      };
    };
    firewall = {
      enable = true;
      allowedTCPPorts = workloadTCPPorts;
    };
  };
}
