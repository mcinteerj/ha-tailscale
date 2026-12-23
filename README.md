# Tailscale for Home Assistant, one per tailnet

Two small Home Assistant apps that each run Tailscale's own program on a different tailnet, side by side on one machine. For a house whose Home Assistant box is a door for two people's networks.

- They run in userspace mode: no network device, no firewall changes, no privileged rights and no access to Home Assistant. They share the host's network, and that is all.
- `tailscale_a` takes a new stable Tailscale the day it is out; `tailscale_b` takes it five days later. Turn on Auto update and Watchdog on both.
- To sign in: start the app, open its Log, and open the link there. Then approve its routes and exit node, and turn off key expiry, in that tailnet's admin console.

- `https_port` (8123 for Home Assistant) also serves that port at `https://<hostname>.<tailnet>.ts.net`, inside the tailnet only.

`app/` and `apps.json` are the source; `python3 make.py` writes the two app folders. Raise `build` in `apps.json` with any change to `app/`.
