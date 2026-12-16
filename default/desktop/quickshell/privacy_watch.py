"""Zanken privacy watcher: prints one JSON line whenever mic/camera use changes.

{"mic": ["app", ...], "cam": ["app", ...], "shutter": true|false|null}

Mic: PulseAudio-compat source-outputs on PipeWire that are not corked and do not
record a sink monitor (visualizers such as cava, volume meters). Camera:
processes holding /dev/video* open. Shutter: the Ideapad firmware camera power
flag (0 = camera switched off by the hardware shutter), null when the laptop has none.
The shutter is polled every 0.5 s; mic and camera users every 1.5 s.
"""
import json
import os
import subprocess
import sys
import time

IGNORE_MEDIA = ("peak detect", "pavucontrol")


def pactl_json(*args):
    try:
        res = subprocess.run(["pactl", "-f", "json", *args], capture_output=True, text=True, timeout=3)
        return json.loads(res.stdout or "[]")
    except (OSError, subprocess.SubprocessError, ValueError):
        return []


def mic_users():
    monitors = {s.get("index") for s in pactl_json("list", "sources")
                if str(s.get("name", "")).endswith(".monitor") or s.get("monitor_of_sink") not in (None, "n/a")}
    names = []
    for out in pactl_json("list", "source-outputs"):
        if out.get("corked") or out.get("source") in monitors:
            continue
        props = out.get("properties") or {}
        media = str(props.get("media.name", "")).lower()
        if any(k in media for k in IGNORE_MEDIA):
            continue
        name = props.get("application.name") or props.get("application.process.binary") or "app"
        if name not in names:
            names.append(name)
    return names


def cam_users():
    names = []
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        fd_dir = f"/proc/{pid}/fd"
        try:
            fds = os.listdir(fd_dir)
        except OSError:
            continue
        for fd in fds:
            try:
                if os.readlink(f"{fd_dir}/{fd}").startswith("/dev/video"):
                    with open(f"/proc/{pid}/comm") as fh:
                        comm = fh.read().strip()
                    if comm not in names:
                        names.append(comm)
                    break
            except OSError:
                continue
    return names


CAMERA_POWER = "/sys/bus/platform/devices/VPC2004:00/camera_power"


def shutter_closed():
    try:
        with open(CAMERA_POWER) as fh:
            return fh.read().strip() == "0"
    except OSError:
        return None


def main():
    once = "--once" in sys.argv
    last = None
    users = {"mic": [], "cam": []}
    tick = 0
    while True:
        if tick % 3 == 0:
            users = {"mic": mic_users(), "cam": cam_users()}
        state = {**users, "shutter": shutter_closed()}
        if state != last:
            print(json.dumps(state), flush=True)
            last = state
        if once:
            return
        tick += 1
        time.sleep(0.5)


if __name__ == "__main__":
    main()
