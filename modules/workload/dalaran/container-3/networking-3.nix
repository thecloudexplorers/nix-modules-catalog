{ lib, ... }:
let
  workloadName = "dalaran";
  workloadNode = 3;
  # Generate hostId at random: `head -c4 /dev/urandom | od -A none -t x4`
  computerId = "bed303ef";
  computerName = "lxc-${workloadName}-${toString workloadNode}";
  ethernetInterfaceName = "eth0";
  # Fixed MAC address so the DHCP reservation on the router (192.168.1.71)
  # stays stable. The router's IPv6 forwards target the SLAAC (EUI-64) address
  # derived from this MAC: 2a02:a441:f08f:0:80:fdff:fe39:9712. Changing the
  # MAC requires updating the router. If the reservation does not stick, set
  # the container option `localMacAddress` in container-3.nix instead.
  ethernetInterfaceMacAddress = "02:80:fd:39:97:12";
  turnPort = 3478;
  turnsPort = 5349;
  # Must match min-port/max-port in ../service-coturn.nix.
  relayPortRange = {
    from = 49152;
    to = 49252;
  };
in
{
  networking = {
    hostId = computerId;
    hostName = computerName;
    enableIPv6 = lib.mkForce true;
    # Use systemd-resolved inside the container.
    # Workaround for bug https://github.com/NixOS/nixpkgs/issues/162686
    useHostResolvConf = lib.mkForce false;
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
      # The nixpkgs coturn module opens no ports itself.
      allowedTCPPorts = [
        turnPort
        turnsPort
      ];
      allowedUDPPorts = [
        turnPort
        turnsPort
      ];
      # UDP media relay range handed out for TURN allocations.
      allowedUDPPortRanges = [ relayPortRange ];
    };
    networkmanager = {
      # Disable networkmanager as it may interfere with DHCP
      # Set all specifics in separate modules
      enable = lib.mkForce false;
    };
  };
}
