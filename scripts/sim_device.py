#!/usr/bin/env python3
"""Virtual ESP32 simulator for JustLynk (pure Python stdlib: HTTP, MQTT, WS).

Examples:
    # HTTP mode (piggybacks pending commands)
    python scripts/sim_device.py --protocol http --url http://localhost:8080 \
        --device-id dev_xxxxxxx --secret jk_dev_...

    # WebSocket mode (/ws/device)
    python scripts/sim_device.py --protocol ws --url http://localhost:8080 \
        --device-id dev_xxxxxxx --secret jk_dev_...

    # MQTT mode (embedded Mochi-MQTT broker)
    python scripts/sim_device.py --protocol mqtt --mqtt-host localhost --mqtt-port 1883 \
        --project-id prj_xxxxxx --device-id dev_xxxxxxx --secret jk_dev_...
"""

import argparse
import base64
import json
import math
import os
import random
import socket
import ssl
import struct
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request


def make_sample_values(tick: int) -> dict:
    temp = round(26.5 + 1.8 * math.sin(tick / 6.0) + random.uniform(-0.2, 0.2), 1)
    soil = round(62.0 + 6.0 * math.cos(tick / 8.0) + random.uniform(-1.0, 1.0), 1)
    return {
        "temperature": temp,
        "soil_moisture": max(0.0, min(100.0, soil)),
    }


def run_http(args: argparse.Namespace) -> int:
    endpoint = args.url.rstrip("/") + "/api/v1/ingest/telemetry"
    print(f"[sim_device][HTTP] Streaming to {endpoint} as {args.device_id} every {args.interval}s")
    tick = 0
    while True:
        values = make_sample_values(tick)
        payload = json.dumps({"values": values}).encode("utf-8")
        req = urllib.request.Request(
            endpoint,
            data=payload,
            method="POST",
            headers={
                "Content-Type": "application/json",
                "X-Device-ID": args.device_id,
                "X-Device-Secret": args.secret,
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=10) as resp:
                res = json.loads(resp.read().decode("utf-8"))
                print(f"[tx] {values} -> ok={res.get('ok')} accepted={res.get('accepted')}")
                for cmd in res.get("commands") or []:
                    print(f"[rx][COMMAND] cmd_id={cmd.get('cmd_id')} {cmd.get('variable')} = {cmd.get('value')}")
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="replace")
            print(f"[err] HTTP {e.code}: {body}", file=sys.stderr)
        except Exception as e:
            print(f"[err] {e}", file=sys.stderr)
        tick += 1
        time.sleep(max(0.2, args.interval))


# ---- Pure stdlib WebSocket client (RFC 6455) ----

def _ws_send_text(sock: socket.socket, text: str) -> None:
    payload = text.encode("utf-8")
    mask = os.urandom(4)
    header = bytearray([0x81])  # FIN + text
    length = len(payload)
    if length < 126:
        header.append(0x80 | length)
    elif length < 65536:
        header.append(0x80 | 126)
        header.extend(struct.pack("!H", length))
    else:
        header.append(0x80 | 127)
        header.extend(struct.pack("!Q", length))
    masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
    sock.sendall(bytes(header) + mask + masked)


def _recv_exact(sock: socket.socket, n: int) -> bytes:
    buf = bytearray()
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            raise EOFError("socket closed")
        buf.extend(chunk)
    return bytes(buf)


def _ws_read_loop(sock: socket.socket, stop: threading.Event) -> None:
    while not stop.is_set():
        try:
            b1, b2 = _recv_exact(sock, 2)
            opcode = b1 & 0x0F
            masked = (b2 & 0x80) != 0
            length = b2 & 0x7F
            if length == 126:
                length = struct.unpack("!H", _recv_exact(sock, 2))[0]
            elif length == 127:
                length = struct.unpack("!Q", _recv_exact(sock, 8))[0]
            mask = _recv_exact(sock, 4) if masked else None
            payload = _recv_exact(sock, length)
            if mask:
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            if opcode == 0x8:  # Close
                stop.set()
                break
            if opcode == 0x9:  # Ping -> Pong
                pong_mask = os.urandom(4)
                hdr = bytearray([0x8A, 0x80 | len(payload)])
                sock.sendall(bytes(hdr) + pong_mask + bytes(b ^ pong_mask[i % 4] for i, b in enumerate(payload)))
                continue
            if opcode == 0x1:  # Text
                print(f"[rx][WS] {payload.decode('utf-8', errors='replace')}")
        except Exception:
            stop.set()
            break


def run_ws(args: argparse.Namespace) -> int:
    parsed = urllib.parse.urlparse(args.url)
    use_tls = parsed.scheme in ("https", "wss")
    host = parsed.hostname or "localhost"
    port = parsed.port or (443 if use_tls else 8080)
    raw_sock = socket.create_connection((host, port), timeout=10)
    sock = ssl.create_default_context().wrap_socket(raw_sock, server_hostname=host) if use_tls else raw_sock

    ws_key = base64.b64encode(os.urandom(16)).decode("ascii")
    handshake = (
        f"GET /ws/device HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Upgrade: websocket\r\n"
        f"Connection: Upgrade\r\n"
        f"Sec-WebSocket-Key: {ws_key}\r\n"
        f"Sec-WebSocket-Version: 13\r\n"
        f"X-Device-ID: {args.device_id}\r\n"
        f"X-Device-Secret: {args.secret}\r\n\r\n"
    )
    sock.sendall(handshake.encode("ascii"))
    resp = b""
    while b"\r\n\r\n" not in resp:
        chunk = sock.recv(4096)
        if not chunk:
            print("[err] WS handshake closed unexpectedly", file=sys.stderr)
            return 1
        resp += chunk
    first_line = resp.split(b"\r\n", 1)[0].decode("ascii", errors="replace")
    if "101" not in first_line:
        print(f"[err] WS handshake rejected: {first_line}", file=sys.stderr)
        return 1

    sock.settimeout(None)
    print(f"[sim_device][WS] Connected to {args.url}/ws/device as {args.device_id}")
    stop = threading.Event()
    reader = threading.Thread(target=_ws_read_loop, args=(sock, stop), daemon=True)
    reader.start()

    tick = 0
    try:
        while not stop.is_set():
            values = make_sample_values(tick)
            msg = json.dumps({"type": "telemetry", "values": values})
            _ws_send_text(sock, msg)
            print(f"[tx][WS] {values}")
            tick += 1
            time.sleep(max(0.2, args.interval))
    finally:
        stop.set()
        sock.close()
    return 0


# ---- Pure stdlib MQTT 3.1.1 QoS 0 client ----

def _mqtt_encode_len(n: int) -> bytes:
    out = bytearray()
    while True:
        byte = n % 128
        n //= 128
        if n > 0:
            byte |= 0x80
        out.append(byte)
        if n == 0:
            break
    return bytes(out)


def _mqtt_str(s: str) -> bytes:
    raw = s.encode("utf-8")
    return struct.pack("!H", len(raw)) + raw


def _mqtt_read_len(sock: socket.socket) -> int:
    mult = 1
    val = 0
    while True:
        b = _recv_exact(sock, 1)[0]
        val += (b & 127) * mult
        if (b & 128) == 0:
            return val
        mult *= 128


def _mqtt_read_loop(sock: socket.socket, stop: threading.Event) -> None:
    while not stop.is_set():
        try:
            header = _recv_exact(sock, 1)[0]
            rem_len = _mqtt_read_len(sock)
            body = _recv_exact(sock, rem_len) if rem_len > 0 else b""
            pkt_type = header >> 4
            if pkt_type == 3 and len(body) >= 2:  # PUBLISH
                tlen = struct.unpack("!H", body[:2])[0]
                topic = body[2 : 2 + tlen].decode("utf-8", errors="replace")
                payload = body[2 + tlen :].decode("utf-8", errors="replace")
                print(f"[rx][MQTT] {topic} -> {payload}")
        except Exception:
            stop.set()
            break


def run_mqtt(args: argparse.Namespace) -> int:
    if not args.project_id:
        print("[err] --project-id is required for --protocol mqtt", file=sys.stderr)
        return 2

    sock = socket.create_connection((args.mqtt_host, args.mqtt_port), timeout=10)
    # CONNECT packet (MQTT 3.1.1, username+password, clean session)
    var_hdr = b"\x00\x04MQTT\x04\xC2\x00\x3C"  # protocol=4, flags=user|pass|clean, keepalive=60
    payload = _mqtt_str(args.device_id) + _mqtt_str(args.device_id) + _mqtt_str(args.secret)
    sock.sendall(b"\x10" + _mqtt_encode_len(len(var_hdr) + len(payload)) + var_hdr + payload)

    connack_hdr = _recv_exact(sock, 1)[0]
    connack_len = _mqtt_read_len(sock)
    connack_body = _recv_exact(sock, connack_len)
    if (connack_hdr >> 4) != 2 or len(connack_body) < 2 or connack_body[1] != 0:
        code = connack_body[1] if len(connack_body) >= 2 else -1
        print(f"[err] MQTT CONNACK rejected (code={code})", file=sys.stderr)
        return 1

    sock.settimeout(None)
    tel_topic = f"justlynk/{args.project_id}/{args.device_id}/telemetry"
    cmd_topic = f"justlynk/{args.project_id}/{args.device_id}/command"

    # SUBSCRIBE to command topic (QoS 0)
    sub_body = struct.pack("!H", 1) + _mqtt_str(cmd_topic) + b"\x00"
    sock.sendall(b"\x82" + _mqtt_encode_len(len(sub_body)) + sub_body)

    print(f"[sim_device][MQTT] Connected to {args.mqtt_host}:{args.mqtt_port}")
    print(f"[sim_device][MQTT] PUB {tel_topic} | SUB {cmd_topic}")

    stop = threading.Event()
    reader = threading.Thread(target=_mqtt_read_loop, args=(sock, stop), daemon=True)
    reader.start()

    tick = 0
    try:
        while not stop.is_set():
            values = make_sample_values(tick)
            pub_body = _mqtt_str(tel_topic) + json.dumps(values).encode("utf-8")
            sock.sendall(b"\x30" + _mqtt_encode_len(len(pub_body)) + pub_body)
            print(f"[tx][MQTT] {values}")
            if tick > 0 and tick % 10 == 0:
                sock.sendall(b"\xC0\x00")  # PINGREQ
            tick += 1
            time.sleep(max(0.2, args.interval))
    finally:
        stop.set()
        sock.close()
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="JustLynk virtual ESP32 simulator")
    parser.add_argument("--url", default="http://localhost:8080", help="HTTP/WS backend base URL")
    parser.add_argument("--mqtt-host", default="localhost", help="MQTT broker host")
    parser.add_argument("--mqtt-port", type=int, default=1883, help="MQTT broker port")
    parser.add_argument("--project-id", default="", help="Project ID (prj_..., required for mqtt)")
    parser.add_argument("--device-id", required=True, help="Device ID (dev_...)")
    parser.add_argument("--secret", required=True, help="Device secret (jk_dev_...)")
    parser.add_argument("--protocol", choices=["http", "mqtt", "ws"], default="http")
    parser.add_argument("--interval", type=float, default=2.0, help="Seconds between packets")
    args = parser.parse_args()

    if args.protocol == "http":
        return run_http(args)
    if args.protocol == "ws":
        return run_ws(args)
    return run_mqtt(args)


if __name__ == "__main__":
    raise SystemExit(main())
