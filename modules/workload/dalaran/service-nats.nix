{ lib, ... }:
let
  workloadName = "dalaran";
  workloadNode = 2;
  workloadService = "nats";
  workloadServicePort = 4222;
  computerName = "lxc-${workloadName}-${toString workloadNode}";
in
{
  # Message bus for the Talk signaling server (service-signaling.nix). A real
  # NATS server, instead of the signaling server's built-in "nats://loopback",
  # keeps the option open to cluster the signaling server later.
  services."${workloadService}" = {
    enable = true;
    serverName = computerName;
    port = workloadServicePort;
    # Core NATS only; enable JetStream if clustering ever needs persistence.
    jetstream = false;
    settings = {
      # `listen` takes precedence over `port`, which keeps NATS on loopback.
      listen = "127.0.0.1:${toString workloadServicePort}";
      # The module injects `jetstream = {}` when jetstream is false, which
      # nats-server reads as enabled, so force it off.
      jetstream = lib.mkForce false;
    };
  };
  # Deliberately no firewall entry for 4222: NATS must stay unreachable from
  # outside this container.
}
