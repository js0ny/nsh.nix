"""Read a longbridge/nsh GitHub release from standard input."""

import base64
import json
import sys
from pathlib import Path

release = json.load(sys.stdin)
assets = {asset["name"]: asset["digest"] for asset in release["assets"]}
names = ["nsh-web.tar.gz"]
for target in ("linux-x86_64", "linux-arm64", "macos-arm64"):
    for prefix in ("", "gpui-", "tui-"):
        names.append(f"nsh-{prefix}{target}.tar.gz")

hashes = {}
for name in sorted(names):
    digest = assets.get(name)
    if not digest or not digest.startswith("sha256:"):
        sys.exit(f"Missing SHA-256 digest for {name}")
    raw = bytes.fromhex(digest.removeprefix("sha256:"))
    if len(raw) != 32:
        sys.exit(f"Invalid SHA-256 digest for {name}")
    hashes[name] = "sha256-" + base64.b64encode(raw).decode()

sources = {"version": release["tag_name"].removeprefix("v"), "hashes": hashes}
path = Path(__file__).resolve().parents[1] / "packages" / "sources.json"
path.write_text(json.dumps(sources, indent=2) + "\n")
