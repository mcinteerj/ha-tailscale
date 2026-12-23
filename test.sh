#!/bin/bash
# Both apps side by side on one host's network: each builds, asks for a sign-in, and exits when its tailscaled dies.
set -euo pipefail
cd "$(dirname "$0")"
for a in tailscale_a tailscale_b; do docker build -q -t $a $a & done; wait
for a in tailscale_a tailscale_b; do
  d=$(mktemp -d); echo "{\"hostname\":\"test\",\"exit_node\":true,\"routes\":[\"192.168.1.0/24\"]}" > "$d/options.json"
  docker rm -f $a >/dev/null 2>&1 || true
  docker run -d --init --name $a --network host -v "$d:/data" $a >/dev/null
done
for a in tailscale_a tailscale_b; do
  for i in $(seq 40); do docker logs $a 2>&1 | grep -q 'https://login.tailscale.com/' && break; sleep 1; done
  docker logs $a 2>&1 | sed -E 's#(login.tailscale.com/a/).*#\1…#'
  docker logs $a 2>&1 | grep -q 'https://login.tailscale.com/'
done
docker stats --no-stream --format '{{.Name}} {{.MemUsage}}'
docker exec tailscale_a pkill tailscaled
for i in $(seq 25); do [ "$(docker inspect -f '{{.State.Running}}' tailscale_a)" = false ] && break; sleep 1; done
[ "$(docker inspect -f '{{.State.Running}} {{.State.ExitCode}}' tailscale_a)" = "false 1" ]
[ "$(docker inspect -f '{{.State.Running}}' tailscale_b)" = true ]
timeout 9 docker stop tailscale_b >/dev/null
echo passed
