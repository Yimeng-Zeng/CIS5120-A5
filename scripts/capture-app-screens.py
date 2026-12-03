"""Capture the real SwiftUI app; location is simulated at Penn for presentation."""
import json
import os
from pathlib import Path
import subprocess
import threading
import time

def run(*args):
    print(" ".join(args), flush=True)
    return subprocess.check_output(args, text=True, timeout=180)

inventory = json.loads(run("xcrun", "simctl", "list", "devices", "available", "--json"))["devices"]
device = next(item for group in inventory.values() for item in group if "iPhone" in item["name"])
udid = device["udid"]
bundle = "edu.upenn.cis5120.yimengz.rubberbandroutes"
output = Path("app-screenshots")
output.mkdir(exist_ok=True)
if device["state"] != "Booted":
    run("xcrun", "simctl", "boot", udid)
run("xcrun", "simctl", "bootstatus", udid, "-b")
run("xcrun", "simctl", "status_bar", udid, "override", "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100")
run("xcrun", "simctl", "install", udid, "/tmp/RoutesBuild/Build/Products/Debug-iphonesimulator/RubberBandRoutes.app")
run("xcrun", "simctl", "privacy", udid, "grant", "location", bundle)
run("xcrun", "simctl", "privacy", udid, "grant", "location-always", bundle)
alive = threading.Event()
alive.set()
def refresh_location():
    while alive.is_set():
        run("xcrun", "simctl", "location", udid, "set", "39.9522,-75.1932")
        time.sleep(6)
threading.Thread(target=refresh_location, daemon=True).start()

for name, args, wait in [
    ("01-goal-setup", [], 6),
    ("02-campus-map", ["--capture-map"], 60),
    ("03-place-browser", ["--capture-map", "--capture-places"], 8),
    ("04-center-city-map", ["--capture-map", "--capture-city"], 40),
]:
    run("xcrun", "simctl", "launch", "--terminate-running-process", udid, bundle, *args)
    time.sleep(wait)
    run("xcrun", "simctl", "io", udid, "screenshot", str(output / f"{name}.png"))
alive.clear()
(output / "context.json").write_text(json.dumps({"source_commit": os.getenv("GITHUB_SHA"), "device": device,
    "location": "SIMULATED: Van Pelt Library, Penn", "routing": "Actual MapKit requests; no fixture geometry",
    "capture_helpers": "Launch arguments select existing screens; separate from PR #1"}, indent=2))
