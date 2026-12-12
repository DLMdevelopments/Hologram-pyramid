#!/usr/bin/env python3
"""Send the single-character commands understood by the Game Engine script embedded in
monkey_au.blend ("s" plays the AU1 inner-brow action frames 1-10, "a" frames 11-20)."""
import argparse
import socket
import time


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("command", help="text to send, e.g. s or a")
    ap.add_argument("--port", type=int, default=52248)
    ap.add_argument("--hold", type=float, default=3.0, help="seconds to keep the connection open")
    args = ap.parse_args()
    deadline = time.time() + 30
    while True:
        try:
            sock = socket.create_connection(("127.0.0.1", args.port), timeout=2)
            break
        except OSError:
            if time.time() > deadline:
                raise
            time.sleep(0.5)
    time.sleep(1.0)  # let the game loop accept() the connection first
    sock.sendall(args.command.encode())
    print("[bge_client] sent %r" % args.command, flush=True)
    time.sleep(args.hold)
    sock.close()


if __name__ == "__main__":
    main()
