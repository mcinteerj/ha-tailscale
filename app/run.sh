#!/bin/sh
# Starts tailscaled, applies the options, prints the sign-in link when one is needed.
# Exits when tailscaled dies or stops answering, so that Home Assistant's watchdog starts it again.
set -u
OPTS=${OPTS:-/data/options.json} STATE=${STATE:-/data/tailscale} SOCK=/tmp/tailscaled.sock
opt() { jq -r "$1" "$OPTS"; }
ts() { timeout "${T:-20}" tailscale --socket="$SOCK" "$@"; }
mkdir -p "$STATE"

# Userspace: no network device, no firewall rules, no extra rights, and two of these can run side by side.
tailscaled --tun=userspace-networking --statedir="$STATE" --socket="$SOCK" --port=0 --no-logs-no-support 2>>/tmp/tailscaled.log &
PID=$!
trap 'kill $PID 2>/dev/null; wait $PID; exit 0' TERM INT
state() { ts status --json --peers=false 2>/dev/null | jq -r '.BackendState // empty'; }

n=0; until [ -n "$(state)" ]; do
  n=$((n+1)); { [ $n -gt 30 ] || ! kill -0 $PID 2>/dev/null; } && { echo "tailscaled did not start:"; tail -n 40 /tmp/tailscaled.log; exit 1; }
  sleep 1
done

up() {
  ts up --reset --timeout=15s --accept-dns=false --accept-routes=false --hostname="$(opt .hostname)" \
    --advertise-exit-node="$(opt .exit_node)" --advertise-routes="$(opt '.routes | join(",")')" 2>&1
}
# https://<name>.<tailnet>.ts.net, on the tailnet only, to a plain http port of this machine. Passed on as TCP, so
# Home Assistant sees an ordinary connection and needs no trusted proxy. The tailnet must have HTTPS certificates on.
serve() {
  p=$(opt '.https_port // 0')
  ts serve reset
  [ "$p" = 0 ] || ts serve --bg --tls-terminated-tcp=443 "tcp://127.0.0.1:$p" 2>&1
}
echo "Tailscale $(tailscale version | head -n 1), as $(opt .hostname)"
up | grep -v '^$'

last="" bad=0 link=""
while kill -0 $PID 2>/dev/null; do
  s=$(state)
  if [ -z "$s" ]; then bad=$((bad+1)); [ $bad -ge 4 ] && { echo "tailscaled stopped answering"; kill $PID; exit 1; }; else bad=0; fi
  if [ -n "$s" ] && [ "$s" != "$last" ]; then echo "$(date '+%F %T') $s $(ts ip -4 2>/dev/null)"; last=$s; [ "$s" = Running ] && serve; fi
  if [ "$s" = NeedsLogin ]; then
    l=$(ts status --json --peers=false | jq -r '.AuthURL // empty')
    if [ -z "$l" ]; then up >/dev/null; elif [ "$l" != "$link" ]; then echo "Sign in here: $l"; link=$l; fi
  fi
  [ "$(wc -c < /tmp/tailscaled.log)" -gt 2000000 ] && : > /tmp/tailscaled.log
  sleep 15 & wait $!
done
echo "tailscaled ended:"; tail -n 40 /tmp/tailscaled.log; exit 1
