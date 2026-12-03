"""Capture real simulator renders after CI builds; no fabricated GPS or device claims."""
import json
import os
from pathlib import Path
import subprocess
import time

def run(*args):
    print(" ".join(args), flush=True)
    return subprocess.check_output(args, text=True, timeout=180)

inventory = json.loads(run("xcrun", "simctl", "list", "devices", "available", "--json"))["devices"]
devices = [item for group in inventory.values() for item in group]
output = Path("simulator-screenshots")
output.mkdir(exist_ok=True)

for kind, name_filter, product, bundle in [
    ("iphone", "iPhone", "/tmp/HelloWorldBuild/Build/Products/Debug-iphonesimulator/HelloWorld.app", "edu.upenn.cis5120.yimengz.helloworld"),
    ("watch", "Apple Watch", "/tmp/HelloWorldBuild/Build/Products/Debug-watchsimulator/HelloWorld Watch.app", "edu.upenn.cis5120.yimengz.helloworld.watchkitapp"),
]:
    device = next(item for item in devices if name_filter in item["name"])
    udid = device["udid"]
    if device["state"] != "Booted":
        run("xcrun", "simctl", "boot", udid)
    run("xcrun", "simctl", "bootstatus", udid, "-b")
    run("xcrun", "simctl", "install", udid, product)
    for screen, args in [("hello", []), ("styles", ["--show-styles"])]:
        run("xcrun", "simctl", "launch", "--terminate-running-process", udid, bundle, *args)
        time.sleep(4)
        run("xcrun", "simctl", "io", udid, "screenshot", str(output / f"{kind}-{screen}.png"))
    run("xcrun", "simctl", "shutdown", udid)

(output / "context.json").write_text(json.dumps({"devices": devices, "source_commit": os.getenv("GITHUB_SHA")}, indent=2))
