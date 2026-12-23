#!/usr/bin/env python3
"""Writes each app's folder from app/ and apps.json. `make.py update` first takes a new Tailscale:
tailscale_a gets the newest stable at once, tailscale_b what the other has had for five days.
After changing app/, raise "build" in apps.json: Home Assistant only updates when the version changes."""
import datetime
import json
import pathlib
import re
import sys
import urllib.request

HERE = pathlib.Path(__file__).parent
FIRST, SECOND, WAIT = "tailscale_a", "tailscale_b", 5


def get(url):
    with urllib.request.urlopen(url, timeout=30) as r:
        return r.read().decode().strip()


def num(v):
    return tuple(map(int, v.split(".")))


def take(app, version):
    app.update(tailscale=version, build=1, since=str(datetime.date.today()))


apps = json.loads((HERE / "apps.json").read_text())
if sys.argv[1:] == ["update"]:
    a, b = apps[FIRST], apps[SECOND]
    age = (datetime.date.today() - datetime.date.fromisoformat(a["since"])).days
    if age >= WAIT and num(a["tailscale"]) > num(b["tailscale"]):
        take(b, a["tailscale"])
    newest = json.loads(get("https://pkgs.tailscale.com/stable/?mode=json"))["TarballsVersion"]
    if not re.fullmatch(r"\d+\.\d+\.\d+", newest):
        sys.exit(f"odd version: {newest!r}")
    # Not while the second is still behind and waiting, or a run of releases would never reach it.
    if num(newest) > num(a["tailscale"]) and a["tailscale"] == b["tailscale"]:
        take(a, newest)
    (HERE / "apps.json").write_text("{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in apps.items()) + "\n}\n")

for slug, app in apps.items():
    v, out = app["tailscale"], HERE / slug
    out.mkdir(exist_ok=True)
    hashes = {}
    for arch in ("amd64", "arm64"):
        h = get(f"https://pkgs.tailscale.com/stable/tailscale_{v}_{arch}.tgz.sha256")
        if not re.fullmatch(r"[0-9a-f]{64}", h):
            sys.exit(f"odd hash for {v} {arch}")
        hashes[arch] = h
    fill = {"@V@": v, "@AMD@": hashes["amd64"], "@ARM@": hashes["arm64"], "@VERSION@": f"{v}.{app['build']}",
            "@SLUG@": slug, "@NAME@": app["name"], "@HOST@": app["host"], "@DESC@": app["desc"]}
    for f in (HERE / "app").iterdir():
        text = f.read_text()
        for k, x in fill.items():
            text = text.replace(k, x)
        (out / f.name).write_text(text)
