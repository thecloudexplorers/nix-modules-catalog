# dalaran

Nextcloud (container `dalaran-1`), served over HTTPS by a local nginx, plus the
Nextcloud Talk high performance backend (HPB) in `dalaran-2` and `dalaran-3`.

| Node        | Runs                                   | LAN IP         | MAC                 |
| ----------- | -------------------------------------- | -------------- | ------------------- |
| `dalaran-1` | Nextcloud                              | `192.168.1.69` | `7a:1e:46:b4:6f:11` |
| `dalaran-2` | NATS + `nextcloud-spreed-signaling`    | `192.168.1.164` | `6a:a3:5e:2c:64:f9` |
| `dalaran-3` | coturn (STUN/TURN)                     | `192.168.1.210` | `52:d9:58:a5:42:3d` |

## Handy commands

Run on the host. `nextcloud-occ` is Nextcloud's admin CLI.

```bash
# Shell / logs
sudo nixos-container root-login dalaran-1
sudo nixos-container run dalaran-1 -- journalctl -u nextcloud-cron.service -f
sudo nixos-container run dalaran-1 -- journalctl -u phpfpm-nextcloud.service -f
sudo nixos-container run dalaran-1 -- tail -f /var/lib/nextcloud/data/nextcloud.log

# Status / health
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ status
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ check
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ app:list
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ config:list system

# Background jobs
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ background-job:running
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ background-job:history
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ background-job:list
sudo nixos-container run dalaran-1 -- systemctl list-timers 'nextcloud-*'

# Preview generation (long running: use tmux/screen or systemd-run)
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ preview:pre-generate -vvv
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ preview:generate-all -vvv
sudo nixos-container run dalaran-1 -- systemd-run --uid=nextcloud --unit=preview-pregenerate nextcloud-occ preview:pre-generate -vvv
sudo nixos-container run dalaran-1 -- journalctl -u preview-pregenerate -f

# Files
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ files:scan --all
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ files:scan <user>

# Users / SSO (see docs/nextcloud-kanidm-sso.md)
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ user:list
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ user_oidc:provider kanidm

# Maintenance mode / repair
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ maintenance:mode --on
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ maintenance:mode --off
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ maintenance:repair
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ db:add-missing-indices

# Container lifecycle (avoid unless recovering; see docs/go-horse-container-commands.md)
sudo nixos-container restart dalaran-1

# Talk HPB
sudo nixos-container run dalaran-2 -- journalctl -u nextcloud-spreed-signaling.service -f
sudo nixos-container run dalaran-2 -- journalctl -u nats.service -f
sudo nixos-container run dalaran-3 -- journalctl -u coturn.service -f
sudo nixos-container run dalaran-1 -- journalctl -u nextcloud-talk-setup.service -n 50 --no-pager
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ talk:signaling:list
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ talk:stun:list
sudo nixos-container run dalaran-1 -- sudo -u nextcloud nextcloud-occ talk:turn:list
curl -i https://talk.raboes28.nl:3478/api/v1/welcome
```

## What runs here

- **Nextcloud 34** ([service-nextcloud.nix](service-nextcloud.nix)),
  with `configureRedis` for caching and `notify_push` for client push.
- **nginx** terminating TLS with the certificate issued by `medivh`.
- **Declarative apps** (`extraApps`): calendar, contacts, deck, notes, tasks,
  news, maps, spreed (Talk), richdocuments, user_oidc, previewgenerator, and
  others. The app store is disabled, so apps change only via the Nix config.
- **`nextcloud-oidc-setup`** oneshot service that (re)registers the Kanidm OIDC
  provider on every boot.
- **`nextcloud-ollama-setup`** oneshot service that (re)points the
  `integration_openai` app at the Ollama server in `cho`
  (`https://ollama.raboes28.nl/v1`, default model `gemma4:12b`) on
  every boot, so the **Assistant** app (pinned to 3.5.0, the last release
  supporting Nextcloud 34) can use it. No API key is needed. `max_tokens` is
  raised to 8192 because thinking models count reasoning against it: with the default of 1000
  its reasoning can use the whole budget and the Assistant shows a blank reply.
- **`nextcloud-taskprocessing-worker`** long-running `occ taskprocessing:worker`
  that runs AI tasks immediately. Without it, tasks wait for the 5 minute cron
  run and the Assistant appears to hang.
- **ffmpeg** on the cron `PATH` for video previews.
- **`nextcloud-talk-setup`** oneshot service that (re)registers the Talk
  signaling server, STUN server and TURN servers with `occ` on every boot, using
  the secrets in `/tmp/dalaran-hpb`. It does not need the HPB to be up.

### Talk HPB (`dalaran-2`, `dalaran-3`)

- **`dalaran-2`**: [service-nats.nix](service-nats.nix) (NATS on loopback only,
  no firewall entry) and [service-signaling.nix](service-signaling.nix)
  (`nextcloud-spreed-signaling` on TCP 3478 with TLS from the `talk` certificate,
  no reverse proxy). It has two backends: the local Nextcloud and the federation
  peer `https://nextcloud.bearman.nl`.
- **`dalaran-3`**: [service-coturn.nix](service-coturn.nix) (STUN/TURN on 3478,
  TURN over TLS on 5349, relay UDP range 49152-49252, REST API shared secret).
- **Signaling only, no Janus.** Calls with more than about 4 participants stay
  peer to peer. Adding Janus later needs `mcu.type = "janus"` and a Janus node.
- **No `external-ip` for coturn.** IPv6 relaying works without it. IPv4 relaying
  behind NAT may not; add `external-ip` once the public IPv4 is known.
- Nextcloud's own 3478 ports were removed; Talk traffic no longer touches
  `dalaran-1`.

## Dependencies

| Dependency       | Where                                      | Purpose            |
| ---------------- | ------------------------------------------ | ------------------ |
| PostgreSQL       | `ironforge` (`ironforge.raboes28.nl:5432`) | Database           |
| Kanidm           | `heartstone` (`idm.raboes28.nl`)           | SSO login          |
| ACME certificate | `medivh` (read-only mount)                 | TLS                |
| ACME certs (HPB) | `medivh` (`talk.`/`turn.raboes28.nl`)      | HPB TLS            |
| Reverse proxy    | `baleroc`                                  | Public entry point |
| Ollama           | `cho` (`ollama.raboes28.nl`)               | Assistant AI       |

## Persistent data (host bind mounts)

- `/mnt/ssd/dalaran/1/var/lib/nextcloud` is the Nextcloud home.
- `/mnt/zdata/dalaran/1/var/lib/nextcloud/data` holds user data.
- `/mnt/ssd/dalaran/1/secrets/{admin,oidc,hpb}` holds the admin password, the
  OIDC client secret and the Talk HPB secrets.
- `/mnt/ssd/dalaran/2/var/lib/nextcloud-spreed-signaling` is the signaling state.
- `/mnt/ssd/dalaran/2/secrets/signaling` and `/mnt/ssd/dalaran/3/secrets/turn`
  hold the HPB secrets of those nodes.

## Talk HPB setup

### Secrets (once, on the host)

The directories are created by `host-data.nix` (mode `0700 root`) when the
configuration is activated, so run `nixos-rebuild switch` first. The new
services stay failed until the files exist; restart the containers afterwards.
Run all commands in one shell, since `$BACKEND` and `$TURN` are shell
variables. Files are
plain text, one value each, owned by root and mode `0600`. Generate each shared
value once and copy it to every node that lists it.

```bash
gen() { openssl rand -hex 32; }
BACKEND=$(gen); TURN=$(gen)

# dalaran-1 (must equal dalaran-2's backend-secret and turn-secret)
echo -n "$BACKEND" | sudo tee /mnt/ssd/dalaran/1/secrets/hpb/backend-secret >/dev/null
echo -n "$TURN"    | sudo tee /mnt/ssd/dalaran/1/secrets/hpb/turn-secret >/dev/null

# dalaran-2
S=/mnt/ssd/dalaran/2/secrets/signaling
echo -n "$BACKEND"         | sudo tee $S/backend-secret >/dev/null
echo -n "$TURN"            | sudo tee $S/turn-secret >/dev/null
openssl rand -hex 32       | sudo tee $S/internalsecret >/dev/null
openssl rand -hex 32       | sudo tee $S/session-hashkey >/dev/null   # 32 or 64 bytes
openssl rand -hex 16       | sudo tee $S/session-blockkey >/dev/null  # 16, 24 or 32 bytes
openssl rand -hex 32       | sudo tee $S/turn-apikey >/dev/null       # required by the module, unused without an MCU
# Federation: must equal oc_trusted_servers.shared_secret on both Nextclouds.
echo -n "<shared secret>"  | sudo tee $S/federation-secret >/dev/null

# dalaran-3 (must equal the TURN secret above)
echo -n "$TURN" | sudo tee /mnt/ssd/dalaran/3/secrets/turn/turn-secret >/dev/null

sudo sh -c 'chmod 0600 /mnt/ssd/dalaran/*/secrets/*/*'  # sh: the glob must expand as root
```

### Network (router and DNS)

- DHCP reservations: `dalaran-2` `192.168.1.164` (MAC `6a:a3:5e:2c:64:f9`),
  `dalaran-3` `192.168.1.210` (MAC `52:d9:58:a5:42:3d`). These are the MACs
  nspawn generated; the `macAddress` option does not apply inside the container,
  so the reservations are pinned to them. Dalaran-1's hosts entry for
  `talk.raboes28.nl` uses the `dalaran-2` address.
- Public DNS: `talk.raboes28.nl` and `turn.raboes28.nl` to the public IP(s).
- Port forwards (IPv4 to the LAN IP, IPv6 firewall rules to the EUI-64 address):
  - TCP 3478 to `dalaran-2` (IPv6 `2a02:a441:f08f:0:68a3:5eff:fe2c:64f9`).
  - TCP+UDP 3478, TCP+UDP 5349 and UDP 49152-49252 to `dalaran-3`
    (IPv6 `2a02:a441:f08f:0:50d9:58ff:fea5:423d`).
  - Remove any old forward of port 3478 to `dalaran-1`.
- Let `medivh` issue the certificates: restart `medivh-1` or run
  `systemctl start acme-talk.raboes28.nl.service acme-turn.raboes28.nl.service`
  there, then restart `dalaran-2` and `dalaran-3` so they pick them up.

### Federation with `nextcloud.bearman.nl`

The peer backend is registered in [service-signaling.nix](service-signaling.nix)
with the `federation-secret`. Both Nextcloud instances must also trust each
other with that same secret, see
[nextcloud-talk-federation.md](https://github.com/thecloudexplorers/nix-modules-catalog/blob/main/docs/nextcloud-talk-federation.md)
(`oc_trusted_servers` pairing, `allow_local_remote_servers`). The peer's
hostnames may need an `extraHosts` entry in `dalaran-2` if they do not resolve
inside the container.

### Verify

- `curl -i https://talk.raboes28.nl:3478/api/v1/welcome` returns `200` with the
  server version.
- `occ talk:signaling:list`, `talk:stun:list` and `talk:turn:list` show the
  `talk.`/`turn.` entries.
- Talk's administration page shows the HPB as connected; a call between two
  external clients succeeds.

## Notes

- The background-job `Server ID` should be `1` (`serverid` in the config).
  Rows with other IDs are stale leftovers from dead processes.
- A `mkdir(): File exists` warning from the News app in the log is a harmless
  upstream race condition.
