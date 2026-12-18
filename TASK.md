# TASK.md – homelab

Status: 2026-11-23. Updated after every work session.
Background and reasoning: [docs/decisions/](docs/decisions/), [docs/threat-model.md](docs/threat-model.md).

## Open

### Next up
- [ ] Deploy torrent self-healing (port sync + `nc` healthchecks), then test: `docker restart gluetun` → qbittorrent/mousehole/pf-watchdog turn unhealthy and get restarted by autoheal within ~2 min, port synced
- [ ] `pf-watchdog`: confirm a real VPN reconnect works (`PUT /v1/vpn/status`). On 2026-12-18 every request failed, but only because the watchdog was cut off from gluetun; never seen working yet
- [ ] Release: `dev` → `main` (PRs #42–#52: Frigate removal, watch folder, pf-watchdog, Node 24 actions, LAN peers + revert, network plan, self-healing)

### Network segmentation (firewall)
Decided 2026-12-16: best practice instead of a router cascade. Firewall: WatchGuard M500 from work (after supervisor OK), OPNsense, living room. TP-Link Omada for switch + AP. Fiber (TKRZ) comes 2027-02.
- [ ] Get M500; buy SATA SSD (120–256 GB) + USB-to-RJ45 console cable
- [ ] Buy Omada VLAN switch (bedroom, trunk over the one wall cable) + Omada AP with VLAN SSIDs; controller: Docker on rock (rule DMZ → mgmt) or OC200
- [ ] Runbook: console, BIOS, OPNsense install, VLANs, rules, tests, rollback
- [ ] VLANs: 10 Home (PC, phone) · 20 DMZ (rock) · 30 Storage (NAS) · 40 IoT (thermostat, Govee, E42A, GrowCam) · 50 Guest
- [ ] Rules: Home → all; DMZ → Storage NFS only; DMZ → GrowCam RTSP only; DMZ/IoT/Guest → Home blocked; internet → DMZ only port forwards
- [ ] Until fiber: FRITZ!Box (Vodafone DSL) stays modem, M500 as exposed host (no PPPoE passthrough); FRITZ WiFi off once the AP runs
- [ ] Fiber 2027-02: TKRZ ships a Genexis FiberTwist (ONT, model unknown) + FRITZ!Box 7590 AX. M500 WAN straight to the FiberTwist; FRITZ!Box only for telephony/DECT if needed (behind the M500). Ask TKRZ: PPPoE or DHCP, access data, VLAN tag; check FiberTwist model = pure ONT/bridge
- [ ] Update `docs/network.md`, `docs/threat-model.md`, ADR "segmentation with OPNsense + VLANs"

### Remaining migrations
- [ ] twitch-old-old (kept): stack with digest-pinned image; `run.py` + `cookies/` stay on the host; port 5000 stays (only twitch uses it)
- [ ] alert2 (kept): fork upstream `raftheunis87/tradingview-to-telegram-webhook-bot` → own repo, Node 14 → 22, Telegram token/chat id via `.env`, CI `dev`/`latest` to GHCR, then stack. Webhook not reachable right now (proxy host removed); if public again: NPM access list with TradingView webhook IPs + secret in the alert payload
- [ ] After backup adapter: Vaultwarden + NPM stacks

### Planned
- [ ] Backups: dedicated 256 GB SATA SSD via USB → restic, nightly systemd timer, documented restore test. **On hold**: USB-SATA adapters lost; buy one for 2.5" + 3.5" with its own 12 V power supply. Until then: local `cp -a …bak` before every migration
- [ ] Renovate for image update PRs (replaces watchtower)
- [ ] Plan Ubuntu 22.04 → 24.04 (standard support ends 2027-04) — **do last**

### Ideas (not decided)
- [ ] Self-hosted GitHub Actions runner on rock (CD on merge to `main`) — skipped for now (2026-11-23)
- [ ] GrowLog CI: also build a `:dev` image (currently only `:latest` from `main`)
- [ ] Jellyfin VAAPI: video transcoding is disabled per user (clients decode HEVC), only remux/audio transcoding is used; VAAPI would still speed up trickplay/thumbnail extraction
- [ ] `sudo` with YubiKey touch (pam-u2f)
- [ ] CrowdSec on the NPM logs
- [ ] Beszel alerts to Discord/Telegram
- [ ] Trivy image scan in CI

## Done

### 2026-12-18 – outage analysis
- [x] 03:34–03:51 DSL line fault (FRITZ!Box: no DSL sync twice, fallback profile); rock itself fine (Beszel no gap)
- [x] autoheal restarted gluetun at 03:39 and 03:42 → qbittorrent, mousehole, pf-watchdog cut off until manual restart ~15:00; port forwarding itself was back at 03:51

### 2026-11-26 – LAN peers tried, reverted (PR #48 → revert)
- [x] Tried: seed a public torrent from the server to the PC over LAN (`FIREWALL_OUTBOUND_SUBNETS`, qBittorrent on any interface)
- [x] Network path OK (`nc` from gluetun to PC port open), but qBittorrent never sends a packet to a manually added LAN peer (tcpdump: 0 packets, also bound to eth0). Reverted: qBittorrent back on `tun0`, no LAN exception
- [x] Instead: copy finished files from the NAS over SMB, add torrent on the PC, *Force recheck*

### 2026-11-24 – torrent pf-watchdog (PR #45)
- [x] `pf-watchdog` deployed: control API key auth works (no 401 on its checks), port forwarded after recreate
- [x] Server pool Netherlands, Switzerland, Sweden; gluetun healthcheck 10 s × 18 (autoheal-safe)

### 2026-11-23 – release + cleanup
- [x] Release #41 (`dev` → `main`): torrent stack
- [x] GrowLog repo PR #1 merged
- [x] `/docker/configs/radarr.bak-6.4.4` deleted
- [x] Frigate removed (PR #42): deployed with `--remove-orphans`, NPM host + DNS record + data deleted; go2rtc stays as viewer
- [x] `~/.git-credentials` + credential helper removed, token revoked
- [x] GitHub email private, push protection on, git `user.email` = noreply address

### 2026-11-23 – torrent stack (PRs #37–#39)
- [x] `stacks/torrent` deployed from `dev`: gluetun (ProtonVPN WireGuard, NAT-PMP port forward), qBittorrent 5.2.3 libtorrent v1, mousehole; NAS `media/mam` mounted at `/media/share/mam`
- [x] Fix: qBittorrent web UI on 8085 inside and outside (CSRF port check)
- [x] Fix: mousehole `MOUSEHOLE_ALLOWED_HOSTS` with the LAN IP
- [x] qBittorrent save path `/data/mam`, LAN subnet auth bypass set in the web UI; Erik: "everything is working"

### 2026-11-17 – home folder
- [x] Old run scripts archived to `~/archive`; only `npm.sh`, `twitch.sh`, `vaultwarden.sh` remain (not migrated yet)
- [x] Removed: old inventory script + output, `~/fetcher` (now on GitHub), SABnzbd backup zip from 2024, old Bitwarden install `~/bwdata`, `~/twds`
- [x] Old fetcher `setup.sh` archived; `~/.env` + `~/.env.save` (Vivosun login, world-readable) deleted; all stack `.env` files are `600`

### 2026-11-17 – secret scan
- [x] gitleaks (full history) on homelab, growlog, vivosun-fetcher: no leaks
- [x] Manual search for camera credentials, domains, public IP, Vivosun/Telegram secrets: none in any repo
- [x] Only finding: personal Gmail address in commit author metadata of all three public repos

### 2026-11-17 – radarr 7
- [x] Radarr 6.4.4 → 7.0.3.10918 (stable, not nightly): config backed up first, DB migration 243 ok, search → SABnzbd works
- [x] Radarr *Allowed Hosts* set (domain, container name, localhost)
- [x] CI now also runs on `chore/`, `fix/`, `docs/`, `ci/` branches

### 2026-11-16 – camera: single stream source
- [x] Fetcher writes credentials only into go2rtc (`rtsp-cam`); `growcam` derived without audio; Frigate pulls from go2rtc and holds no camera password
- [x] Verified: Frigate + go2rtc live, one fetcher log line, recordings without audio

### Releases to `main`
- [x] #5 repo skeleton, CI, Beszel · #9 autoheal, cloudflare-ddns, SSH with two YubiKeys · #15 changedetection, arr, proxy host review · #19 camera stack, host config · #23 Jellyfin, SMART results · #35 teamspeak, portainer, growlog stacks, camera single source, Radarr 7

### 2026-11-16 – compose migration status
- [x] 10 stacks in the repo (16 containers), no `privileged` containers left
- [x] Crafty removed; twitch-old-old and alert2 kept (decision)
- [x] TeamSpeak re-created from `stacks/teamspeak` (not started)
- [x] GrowLog running from `stacks/growlog`
- [x] Old anonymous Jellyfin cache volume removed
- [x] Host step 5: lxd snap removed, unused services disabled
- [x] Drawer drive SMART check done

### 2026-11-16 – stacks/portainer
- [x] Portainer 2.45.3 deployed from `dev`: port 8000 closed, 9443 LAN/VPN by IP, data volume reused

### 2026-11-15 – stacks/jellyfin
- [x] Jellyfin 12.4 deployed from `dev`: works via LAN IP:8096 and domain; cache in fixed folder; iGPU passed in (not enabled)

### 2026-11-15 – spare drives
- [x] sdb (1 TB WD white label, 3.5"): 2 extended self-tests passed, 0 errors → usable as backup drive (second / offline copy); needs a USB-SATA adapter with its own 12 V power supply
- [x] sda (WD Red 2 TB): ruled out (71 UNC errors, 3 failed self-tests)

### 2026-11-13 – host tuning (feature/host-config)
- [x] `/etc/docker/daemon.json`: global log rotation + `live-restore` (containers survived the daemon restart)
- [x] System up to date (apt)
- [x] zram (zstd, 50 %, priority 100) in front of the SSD swap file
- [x] Frigate already uses VA-API automatically; iGPU decodes H.264 + HEVC
- [x] Host config files in `host/`, runbook `docs/runbooks/host-setup.md`

### 2026-11-13 – stacks/camera
- [x] go2rtc (no `privileged`, no capabilities), Frigate, vivosun-fetcher (GHCR) deployed from `dev`; live view OK in Frigate + go2rtc
- [x] vivosun-fetcher in its own repo with CI: `:dev` from `dev`, `:latest` from `main` (fetcher PRs #1, #2), GHCR package public
- [x] Host ports 1984, 8554, 8556, 8557, 8971, 8555/udp closed; only 8555/tcp (WebRTC) remains
- [x] GrowView removed (no longer used)
- [x] `onlyplants` viewer works from outside (5G, PWA)

### 2026-11-13 – stacks/arr
- [x] Sonarr, Radarr, SABnzbd deployed from `dev`; host ports 7878/8989/8080 closed, download client host `sabnzbd:8080`

### 2026-11-13 – stacks/changedetection
- [x] changedetection 0.60.10 deployed from `dev` (upgrade, datastore backed up first), healthy; browser as optional profile

### 2026-11-13 – proxy host review
- [x] Proxy host table in `docs/network.md` (domains as placeholders)
- [x] `onlyplants` (go2rtc :1984) was fully public without auth → path filter in NPM: only `stream.html?src=growcam` + websocket
- [x] Logins confirmed: SABnzbd, Sonarr, Radarr, Beszel; changedetection + Crafty are not proxied (LAN only)
- [x] Beszel stays public via `mon.<domain>` with its own login (decision)
- [x] `alert` proxy host removed (bot had no secret check)

### 2026-11-13 – SSH second key
- [x] YubiKey 1 added; both keys work (PC prefers YubiKey 1, notebook YubiKey 2)

### 2026-11-13 – stacks/autoheal, stacks/cloudflare-ddns
- [x] cloudflare-ddns 1.17.1 deployed from `dev`: non-root, read-only, all caps dropped; records up to date
- [x] autoheal deployed from `dev` (digest-pinned, no network)

### 2026-11-13 – stacks/beszel
- [x] Beszel hub + agent migrated to Compose (pinned 0.21.1, existing volumes reused, secrets in `.env`), deployed from `dev` and running on the host

### 2026-11-13 – feature/repo-skeleton
- [x] Repo structure, README with architecture, threat model, network doc, ADRs 0001–0004, SSH runbook
- [x] CI: shellcheck, yamllint, compose validation, gitleaks
- [x] `scripts/inventory.sh` (read-only host snapshot with secret redaction)
- [x] SSH login with YubiKey 2 (`ed25519-sk`, resident, PIN required) tested
- [x] sshd hardened: FIDO2 keys only, no passwords, no root login (`10-hardening.conf`, verified with `sshd -T`)
- [x] Client `~/.ssh/config` alias: `ssh rock`
- [x] Removed `wg-easy`, `watchtower`, `portainer_agent` (Portainer uses the local socket); `playwright-chrome` is kept
- [x] Portainer disconnected from `media`; Portainer certificate, DDNS entry and DNS record removed
- [x] `certbot.timer` disabled
- [x] Cloudflare: unused tunnel/token cleaned up, API token scope checked; Beszel agent token rotated
- [x] Old `docker run` scripts archived to `~/archive` (700), remaining scripts `chmod 600`
- [x] 3 orphaned anonymous Jellyfin cache volumes identified for removal (Jellyfin stack will use a fixed cache bind mount)
- [x] `docker image prune` + `builder prune`: images 22.1 → 18.2 GB, build cache 4.5 GB → 0.7 GB
- [x] Decision: keep Nginx Proxy Manager ([ADR 0004](docs/decisions/0004-keep-nginx-proxy-manager.md))

### 2026-11-12 – security first pass (on the host)
- [x] Removed router forward 8443 → Portainer 9443; admin panels LAN/VPN-only ([ADR 0001](docs/decisions/0001-admin-panels-vpn-only.md))
- [x] FRITZ!Box WireGuard set up (full tunnel) ([ADR 0002](docs/decisions/0002-fritzbox-wireguard.md))
- [x] Crontab cleaned (daily reboot and screen jobs removed)
- [x] Portainer proxy host removed from NPM
