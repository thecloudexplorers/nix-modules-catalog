{ lib, ... }:
let
  workloadName = "dalaran";
  workloadNode = 2;
  # Generate hostId at random: `head -c4 /dev/urandom | od -A none -t x4`
  computerId = "21a6e01c";
  computerName = "lxc-${workloadName}-${toString workloadNode}";
  ethernetInterfaceName = "eth0";
  # The DHCP reservation on the router (192.168.1.164) is bound to the MAC
  # nspawn generated for this container (6a:a3:5e:2c:64:f9), which stays stable
  # across restarts. `networking.interfaces.eth0.macAddress` does not take
  # effect inside the nspawn container, so it is not set. Dalaran-1 resolves
  # talk.raboes28.nl to this address, see ../container-1/networking-1.nix. The
  # router's IPv6 forward for TCP 3478 targets the SLAAC (EUI-64) address
  # derived from that MAC: 2a02:a441:f08f:0:68a3:5eff:fe2c:64f9. If the
  # container is ever recreated with a new machine name or host machine-id the
  # MAC changes, and the reservation and forwards must be updated.
  workloadTCPPorts = [
    3478 # Signaling server (HTTPS/WSS), the only port reachable from outside.
  ];
  # Dalaran-1's LAN IP (DHCP reservation, see ../container-1/networking-1.nix).
  # Resolved as a static hosts entry rather than public DNS so the backend
  # validation requests stay on the LAN and do not depend on the router's
  # DNS (systemd-resolved does not route arbitrary names through it here).
  nextcloudWorkloadAddressIPv4 = "192.168.1.69";
  nextcloudWorkloadHostName = "nextcloud.raboes28.nl";
in
{
  networking = {
    hostId = computerId;
    hostName = computerName;
    enableIPv6 = lib.mkForce true;
    # Use systemd-resolved inside the container.
    # Workaround for bug https://github.com/NixOS/nixpkgs/issues/162686
    useHostResolvConf = lib.mkForce false;
    extraHosts = ''
      ${nextcloudWorkloadAddressIPv4} ${nextcloudWorkloadHostName}
    '';
    interfaces = {
      "${ethernetInterfaceName}" = {
        name = ethernetInterfaceName;
        useDHCP = lib.mkForce true;
        tempAddress = "disabled";
      };
    };
    firewall = {
      enable = true;
      allowedTCPPorts = workloadTCPPorts;
    };
    networkmanager = {
      # Disable networkmanager as it may interfere with DHCP
      # Set all specifics in separate modules
      enable = lib.mkForce false;
    };
  };
}
