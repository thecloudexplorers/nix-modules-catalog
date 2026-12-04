# norgannon

SearXNG, a private meta search engine, with an HTTPS reverse proxy (container
`norgannon-1`). It is the web search backend of Open WebUI on
[brann](../brann/README.md). Norgannon is the Titan keeper of knowledge.

## Access

- Search endpoint: `https://norgannon.raboes28.nl` (HTTPS on port `443`).
  Open WebUI calls `https://norgannon.raboes28.nl/search?q=<query>` and gets
  JSON back (`search.formats` includes `json`).
- SearXNG listens only on `127.0.0.1:8888`; the container firewall opens only
  `443`, served by nginx.
- There is no user authentication and the bot limiter is off. Keep this endpoint
  on your LAN/VPN and do not forward port `443` from the internet. It is served
  directly by `norgannon-1`, not through Baleroc.
- The router needs a DHCP reservation for MAC `02:68:f1:cb:fd:3b`; the address
  used in [../brann/container-1/networking-1.nix](../brann/container-1/networking-1.nix)
  is `192.168.1.230`. Point the LAN DNS records (A and AAAA) for
  `norgannon.raboes28.nl` at that address. If it changes, update `brann` too.
- The certificate must exist before nginx can serve HTTPS: let
  [medivh](../medivh/README.md) issue it first
  (`systemctl start acme-norgannon.raboes28.nl.service` in `medivh-1`), then
  restart `norgannon-1`.

## Secrets

SearXNG needs a secret key. It is kept outside the Nix store in
`/mnt/ssd/norgannon/1/secrets/searx/searx.env` on the host (directory `0700`
root, created by [host-data.nix](host-data.nix)) and mounted read-only in the
container at `/tmp/norgannon-searx`. Create it once, as root on the host:

```bash
sudo sh -c 'umask 077; echo "SEARX_SECRET_KEY=$(openssl rand -hex 32)" > /mnt/ssd/norgannon/1/secrets/searx/searx.env'
```

## Deploy order

1. Deploy (rebuild the host) with the medivh, norgannon and brann changes.
2. Add the DHCP reservation and the DNS records for `norgannon.raboes28.nl`.
3. Create `searx.env` (see above).
4. Issue the certificate in `medivh-1`, then restart `norgannon-1`.
5. Restart `brann-1`, then try a web search in Open WebUI.

## Handy commands

Run on the host.

```bash
# Shell / logs
sudo nixos-container root-login norgannon-1
sudo nixos-container run norgannon-1 -- journalctl -u searx.service -f
sudo nixos-container run norgannon-1 -- journalctl -u nginx.service -f

# Test a search (JSON), from a LAN machine
curl -s 'https://norgannon.raboes28.nl/search?q=weather+amsterdam&format=json' | head -c 400

# Container lifecycle (avoid unless recovering)
sudo nixos-container restart norgannon-1
```

## What runs here

- SearXNG is the nixpkgs `services.searx` module, configured through
  [service-searx.nix](service-searx.nix). It starts from the default engine set,
  with Brave, DuckDuckGo, Startpage, Qwant and Yahoo disabled (they CAPTCHA,
  rate-limit or deny the home IP) and Mojeek, Bing, Wikipedia and Google enabled. If an
  engine gets blocked, check `unresponsive_engines` in a JSON search result and
  adjust the list. The secret key is substituted from `searx.env` at start.
- Nginx terminates TLS using the certificate from medivh and proxies to
  `127.0.0.1:8888`.
- `norgannon-1` needs internet access to reach the search engines.

## Persistent data

None: SearXNG keeps no state on disk.

- `/mnt/ssd/norgannon/1/secrets/searx` holds `searx.env` (read-only in the
  container).
- `/mnt/ssd/medivh/1/var/lib/acme/norgannon.raboes28.nl` provides the read-only
  TLS certificate.
