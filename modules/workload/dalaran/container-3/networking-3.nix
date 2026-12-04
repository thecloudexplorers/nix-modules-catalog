{ lib, ... }:
let
  workloadName = "dalaran";
  workloadNode = 3;
  # Generate hostId at random: `head -c4 /dev/urandom | od -A none -t x4`
  computerId = "bed303ef";
  computerName = "lxc-${workloadName}-${toString workloadNode}";
  ethernetInterfaceName = "eth0";
  # The DHCP reservation on the router (192.168.1.210) is bound to the MAC
  # nspawn generated for this container (52:d9:58:a5:42:3d), which stays stable
  # across restarts. `networking.interfaces.eth0.macAddress` does not take
  # effect inside the nspawn container, so it is not set. The router's IPv6
  # forwards target the SLAAC (EUI-64) address derived from that MAC:
  # 2a02:a441:f08f:0:50d9:58ff:fea5:423d. If the container is ever recreated
  # with a new machine name or host machine-id the MAC changes, and the
  # reservation and forwards must be updated.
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
