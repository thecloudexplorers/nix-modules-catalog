{ ... }:
let
  # Static IDs: the state directory is bind mounted from the host, where it is
  # owned by these numeric IDs (the container uses `privateUsers = "identity"`).
  # A systemd DynamicUser would get a different uid and the host could not keep
  # the directory owned by it.
  workloadServiceId = 568;
in
{
  users = {
    groups.open-webui.gid = workloadServiceId;
    users.open-webui = {
      uid = workloadServiceId;
      isSystemUser = true;
      group = "open-webui";
    };
  };
}
