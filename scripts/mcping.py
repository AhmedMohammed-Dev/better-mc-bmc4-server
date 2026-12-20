#!/usr/bin/env python3
"""Minecraft Java server list ping (status) over TCP.

Usage: mcping.py <host> <port> [timeout-seconds]
Prints a short summary and exits 0 when the server answers with a status JSON.
"""
import json
import socket
import struct
import sys


def varint(value: int) -> bytes:
    out = b""
    value &= 0xFFFFFFFF
    while True:
        byte = value & 0x7F
        value >>= 7
        if value:
            out += bytes([byte | 0x80])
        else:
            out += bytes([byte])
            return out


def read_varint(sock: socket.socket):
    num = 0
    for i in range(5):
        data = sock.recv(1)
        if not data:
            raise ConnectionError("connection closed")
        byte = data[0]
        num |= (byte & 0x7F) << (7 * i)
        if not byte & 0x80:
            return num
    raise ValueError("varint too long")


def read_exact(sock: socket.socket, count: int) -> bytes:
    buf = b""
    while len(buf) < count:
        chunk = sock.recv(count - len(buf))
        if not chunk:
            raise ConnectionError("connection closed")
        buf += chunk
    return buf


def ping(host: str, port: int, timeout: float) -> dict:
    with socket.create_connection((host, port), timeout=timeout) as sock:
        sock.settimeout(timeout)
        host_bytes = host.encode("utf-8")
        handshake = (
            varint(0x00)
            + varint(765)  # protocol version for Minecraft 1.20.1
            + varint(len(host_bytes))
            + host_bytes
            + struct.pack(">H", port)
            + varint(1)  # next state: status
        )
        sock.sendall(varint(len(handshake)) + handshake)
        sock.sendall(varint(1) + varint(0x00))
        _length = read_varint(sock)
        _packet_id = read_varint(sock)
        json_len = read_varint(sock)
        payload = read_exact(sock, json_len)
        return json.loads(payload.decode("utf-8", errors="replace"))


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    host = sys.argv[1]
    port = int(sys.argv[2])
    timeout = float(sys.argv[3]) if len(sys.argv) > 3 else 15.0
    try:
        data = ping(host, port, timeout)
    except Exception as exc:  # noqa: BLE001
        print(f"PING FAILED {host}:{port}: {type(exc).__name__}: {exc}")
        return 1
    if not isinstance(data, dict) or "version" not in data or "players" not in data:
        # Forge answers pings with {"text": "Server is still starting! ..."} while it boots.
        message = data.get("text") if isinstance(data, dict) else data
        print(f"PING NOT READY {host}:{port}: {message!r}")
        return 3
    version = data.get("version", {})
    players = data.get("players", {})
    desc = data.get("description", "")
    if isinstance(desc, dict):
        desc = desc.get("text") or str(desc)
    mods = data.get("forgeData", {}).get("mods") or data.get("modinfo", {}).get("modList") or []
    print(f"PING OK {host}:{port}")
    print(f"  version: {version.get('name')} (protocol {version.get('protocol')})")
    print(f"  players: {players.get('online', 0)}/{players.get('max', 0)}")
    print(f"  motd: {desc!r}")
    print(f"  mods: {len(mods)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
