#!/bin/sh
# Port-forwarding watchdog for gluetun (ProtonVPN NAT-PMP).
# 1. Port sync: every check, qBittorrent's listen port is set to gluetun's forwarded
#    port if they differ. gluetun's up command sends the port only once; if
#    qBittorrent was restarting or cut off at that moment, the port got lost.
# 2. Reconnect: if no port is forwarded for MAX_FAILS checks in a row, reconnect
#    the VPN inside gluetun through its control API (new server from the pool).
# If this container itself is cut off from gluetun (control API unreachable), its
# healthcheck fails and autoheal restarts it (see compose.yaml).
set -u

API=http://127.0.0.1:8000
QBT=http://127.0.0.1:8085/api/v2/app   # localhost bypass in qBittorrent, no login
KEY="${GLUETUN_API_KEY:?set GLUETUN_API_KEY}"
CHECK_INTERVAL="${CHECK_INTERVAL:-60}"   # seconds between checks
MAX_FAILS="${MAX_FAILS:-3}"              # 3 x 60 s = reconnect after ~3 min without a port
GRACE="${GRACE:-180}"                    # wait after start / reconnect before checking

log() { echo "$(date '+%F %T') $*"; }
api() { wget -qO- -T 10 --header="X-API-Key: $KEY" "$@"; }
vpn() {
  api --method=PUT --header='Content-Type: application/json' \
    --body-data="{\"status\":\"$1\"}" "$API/v1/vpn/status" >/dev/null
}
forwarded_port() {  # prints the port, 0 if none, nothing if the API is unreachable
  api "$API/v1/portforward" | sed -n 's/.*"port":\([0-9]*\).*/\1/p'
}
sync_qbt() {  # $1 = forwarded port
  cur="$(wget -qO- -T 10 "$QBT/preferences" | sed -n 's/.*"listen_port":\([0-9]*\).*/\1/p')"
  [ -z "$cur" ] && { log "qBittorrent API unreachable"; return; }
  [ "$cur" = "$1" ] && return
  if wget -qO- -T 10 --post-data \
    "json={\"listen_port\":$1,\"current_network_interface\":\"tun0\",\"random_port\":false,\"upnp\":false}" \
    "$QBT/setPreferences" >/dev/null; then
    log "qBittorrent port $cur -> $1"
  else
    log "qBittorrent port update failed"
  fi
}

log "started: check every ${CHECK_INTERVAL}s, reconnect after ${MAX_FAILS} misses"
sleep "$GRACE"
fails=0
while true; do
  port="$(forwarded_port)"
  if [ -z "$port" ]; then
    log "gluetun control API unreachable"   # healthcheck + autoheal handle this
    sleep "$CHECK_INTERVAL"
    continue
  fi
  if [ "$port" -gt 0 ] 2>/dev/null; then
    [ "$fails" -gt 0 ] && log "port $port forwarded again"
    fails=0
    sync_qbt "$port"
  else
    fails=$((fails + 1))
    log "no forwarded port ($fails/$MAX_FAILS)"
  fi
  if [ "$fails" -ge "$MAX_FAILS" ]; then
    log "reconnecting VPN"
    vpn stopped || log "stop request failed"
    sleep 5
    vpn running || log "start request failed"
    fails=0
    sleep "$GRACE"
    continue
  fi
  sleep "$CHECK_INTERVAL"
done
