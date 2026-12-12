#!/usr/bin/env python3
"""Stand-in for the Blender server: accept the ros_blender_bridge.py TCP client on
127.0.0.1:52248 and append everything it sends to a file until --duration elapses."""
import argparse
import socket
import time


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("output")
    ap.add_argument("--port", type=int, default=52248)
    ap.add_argument("--duration", type=float, default=30.0)
    args = ap.parse_args()

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    for _ in range(30):  # the port may still be held by a scene that is shutting down
        try:
            srv.bind(("127.0.0.1", args.port))
            break
        except OSError:
            time.sleep(1.0)
    else:
        srv.bind(("127.0.0.1", args.port))
    srv.listen(1)
    srv.settimeout(args.duration)
    print("[recorder] listening on 127.0.0.1:%d" % args.port, flush=True)
    end = time.time() + args.duration
    try:
        conn, addr = srv.accept()
    except socket.timeout:
        print("[recorder] no client connected", flush=True)
        return
    print("[recorder] client connected from %s:%d" % addr, flush=True)
    with open(args.output, "wb") as out:
        while time.time() < end:
            conn.settimeout(max(0.1, end - time.time()))
            try:
                data = conn.recv(4096)
            except socket.timeout:
                break
            if not data:
                break
            out.write(data)
            out.flush()
            print("[recorder] received: %s" % data.decode(errors="replace"), flush=True)
    conn.close()
    srv.close()


if __name__ == "__main__":
    main()
