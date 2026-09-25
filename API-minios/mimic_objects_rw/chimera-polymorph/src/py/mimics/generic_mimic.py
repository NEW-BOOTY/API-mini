#!/usr/bin/env python3
"""Generic Python mimic for web, device, command."""
import requests
import socket
import subprocess
import sys

def web_mimic(url, *actions):
    s = requests.Session()
    if "fetch" in actions:
        r = s.get(url, timeout=10)
        print(r.text[:200])
    if "post" in actions:
        s.post(url, data="mimic_data", timeout=10)

def device_mimic(target, *actions):
    host, port = target.split(":")
    port = int(port)
    if "test" in actions:
        with socket.socket() as s:
            s.settimeout(5)
            s.connect((host, port))
            print("Port open")
    if "send" in actions:
        with socket.socket() as s:
            s.connect((host, port))
            s.sendall(b"HELLO")

def command_mimic(cmd, *actions):
    if "exec" in actions:
        subprocess.run(cmd.split())

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: generic_mimic.py <type> <target> [actions...]")
        sys.exit(1)
    mtype = sys.argv[1]
    target = sys.argv[2]
    actions = sys.argv[3:]
    if mtype == "web":
        web_mimic(target, *actions)
    elif mtype == "device":
        device_mimic(target, *actions)
    elif mtype == "command":
        command_mimic(target, *actions)
