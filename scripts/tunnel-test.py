#!/usr/bin/env python3
"""Throwaway check: which free TCP tunnel services work from a GitHub runner."""
import os
import re
import signal
import socket
import subprocess
import sys
import threading
import time

PORT = 25565


def echo_server():
    srv = socket.socket()
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", PORT))
    srv.listen(50)

    def handle(conn):
        try:
            while True:
                data = conn.recv(1024)
                if not data:
                    break
                conn.sendall(data)
        except OSError:
            pass
        finally:
            conn.close()

    while True:
        conn, _ = srv.accept()
        threading.Thread(target=handle, args=(conn,), daemon=True).start()


SSH_COMMON = [
    "ssh", "-T",
    "-o", "StrictHostKeyChecking=no",
    "-o", "UserKnownHostsFile=/dev/null",
    "-o", "ServerAliveInterval=20",
    "-o", "ServerAliveCountMax=3",
    "-o", "ConnectTimeout=15",
]

PROVIDERS = [
    ("bore.pub", ["./bore", "local", str(PORT), "--to", "bore.pub"], r"bore\.pub:(\d+)"),
    ("pinggy", SSH_COMMON + ["-p", "443", "-R0:127.0.0.1:%d" % PORT, "tcp@a.pinggy.io"],
     r"([A-Za-z0-9.-]+\.pinggy\.link):(\d+)"),
    ("serveo", SSH_COMMON + ["-R", "0:127.0.0.1:%d" % PORT, "serveo.net"], r"serveo\.net:(\d+)"),
    ("localhost.run", SSH_COMMON + ["-R", "0:127.0.0.1:%d" % PORT, "nokey@localhost.run"],
     r"([A-Za-z0-9.-]+\.lhr\.life):(\d+)"),
    ("pinggy-http", SSH_COMMON + ["-p", "443", "-R0:127.0.0.1:%d" % PORT, "tcp@a.pinggy.io"],
     r"tcp://([A-Za-z0-9.-]+):(\d+)"),
]


def test_echo(host, port, timeout=10.0):
    with socket.create_connection((host, port), timeout=timeout) as sock:
        sock.settimeout(timeout)
        msg = b"minecraft-tunnel-test"
        sock.sendall(msg)
        got = b""
        while len(got) < len(msg):
            chunk = sock.recv(1024)
            if not chunk:
                break
            got += chunk
        return got == msg


def run_provider(name, cmd, regex):
    log = f"/tmp/tunnel-{name}.log"
    with open(log, "w") as fh:
        proc = subprocess.Popen(cmd, stdout=fh, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                                start_new_session=True)
    address = None
    deadline = time.time() + 35
    try:
        while time.time() < deadline:
            time.sleep(1.5)
            text = open(log, errors="replace").read()
            m = re.search(regex, text)
            if m:
                host, port = m.group(1), int(m.group(2) if m.lastindex and m.lastindex >= 2 else m.group(1))
                if m.lastindex == 1:  # regex captured only the port (bore.pub / serveo)
                    host, port = name.split(".")[0] + "." + name.split(".")[1], int(m.group(1))
                address = (host, port)
                break
            if proc.poll() is not None:
                break
        ok = False
        if address:
            try:
                ok = test_echo(*address)
            except Exception as exc:  # noqa: BLE001
                print(f"   echo failed via {address}: {exc}")
        print(f"RESULT {name}: address={address} echo_ok={ok}")
        text = open(log, errors="replace").read()
        print("   log tail:", " | ".join(text.strip().splitlines()[-6:])[:700])
    finally:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except OSError:
            pass


def main():
    threading.Thread(target=echo_server, daemon=True).start()
    time.sleep(1)
    for name, cmd, regex in PROVIDERS:
        print(f"=== testing {name} ===", flush=True)
        run_provider(name, cmd, regex)
    return 0


if __name__ == "__main__":
    sys.exit(main())
