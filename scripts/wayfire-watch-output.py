#!/usr/bin/env python3
"""Stream the currently focused Wayfire output name to stdout (one line per change).

Uses Wayfire's built-in ipc + ipc-rules socket (`WAYFIRE_SOCKET`):
  1. Queries `window-rules/get-focused-output` for the initial active output.
  2. Watches `output-gain-focus` events so empty monitors with zero windows
     still track keyboard/pointer focus accurately.
Exits silently if WAYFIRE_SOCKET is unavailable or ipc-rules is not enabled.
"""

import glob
import json
import os
import socket
import struct
import sys


def find_socket():
    env_sock = os.environ.get("WAYFIRE_SOCKET", "").strip()
    if env_sock and os.path.exists(env_sock):
        return env_sock
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    for pattern in ("wayfire-wayland-*.socket", "wayfire-*.socket"):
        matches = sorted(glob.glob(os.path.join(runtime, pattern)))
        for p in matches:
            if os.path.exists(p):
                return p
    return ""


def send_msg(sock, obj):
    payload = json.dumps(obj).encode("utf-8")
    sock.sendall(struct.pack("<I", len(payload)) + payload)


def recv_exact(sock, n):
    buf = bytearray()
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            return None
        buf.extend(chunk)
    return bytes(buf)


def recv_msg(sock):
    hdr = recv_exact(sock, 4)
    if hdr is None:
        return None
    (length,) = struct.unpack("<I", hdr)
    if length == 0 or length > 16 * 1024 * 1024:
        return None
    body = recv_exact(sock, length)
    if body is None:
        return None
    return json.loads(body.decode("utf-8", errors="replace"))


def extract_name(msg):
    if not isinstance(msg, dict):
        return ""
    for key in ("output", "info"):
        sub = msg.get(key)
        if isinstance(sub, dict):
            name = str(sub.get("name") or "").strip()
            if name:
                return name
    return str(msg.get("name") or "").strip()


def main():
    sock_path = find_socket()
    if not sock_path:
        return 0

    try:
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.settimeout(3.0)
        sock.connect(sock_path)
    except OSError:
        return 0

    last_name = ""

    def emit(name):
        nonlocal last_name
        if name and name != last_name:
            last_name = name
            sys.stdout.write(name + "\n")
            sys.stdout.flush()

    try:
        # 1. Initial focused output
        send_msg(sock, {"method": "window-rules/get-focused-output"})
        reply = recv_msg(sock)
        if not isinstance(reply, dict) or reply.get("error"):
            return 0
        emit(extract_name(reply))

        # 2. Subscribe to output focus transitions
        send_msg(sock, {
            "method": "window-rules/events/watch",
            "data": {"events": ["output-gain-focus"]},
        })
        ack = recv_msg(sock)
        if not isinstance(ack, dict) or ack.get("error"):
            return 0

        sock.settimeout(None)
        while True:
            ev = recv_msg(sock)
            if ev is None:
                break
            if ev.get("event") == "output-gain-focus":
                emit(extract_name(ev))
    except (OSError, ValueError, KeyboardInterrupt):
        return 0
    finally:
        try:
            sock.close()
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
