#!/usr/bin/env python
"""Check the AU packets recorded from ros_blender_bridge.py against the packets the
expression pipeline should produce for a behaviour script, re-deriving them from
cfg/gestos.yaml with the same rules as gestion_gestos.py and ros_blender_bridge.py.
Also lists gestures of cfg/gestos.yaml that the bridge cannot send (AU not in its face table).
Prints [check] lines and exits 0 when every expected packet was received in order."""
from __future__ import print_function

import argparse
import ast
import struct
import sys

import yaml

# Keys of the initial face table `rostro` in ros_blender_bridge.py.
BRIDGE_AUS = set([0, 1, 2, 4, 5, 9, 12, 15, 25, 27, 45, 51, 52, 53, 54, 61, 62, 63, 64] + list(range(100, 110)))


def f32(x):
    """Round to float32 like the AUlist/expresion message fields."""
    return struct.unpack("f", struct.pack("f", x))[0]


def split_packets(text):
    """Split the concatenated TCP stream '[[..],[..]][[..]]...' into top-level lists."""
    packets, depth, start = [], 0, None
    for i, ch in enumerate(text):
        if ch == "[":
            if depth == 0:
                start = i
            depth += 1
        elif ch == "]":
            depth -= 1
            if depth == 0:
                packets.append(ast.literal_eval(text[start:i + 1]))
    return packets


def expected_packets(gestures, behaviour):
    face = dict((au, 1) for au in BRIDGE_AUS)
    out = []
    for i in range(len(behaviour)):
        scene = behaviour["esc_%d" % i]
        aus = list(gestures[scene["expresion"]]["aus"]) + list(scene["ua_extras"])
        it, tt = f32(scene["intensidad_total"]), f32(scene["tiempo_total"])
        packet = []
        for k in range(0, len(aus), 2):
            au, inten = int(f32(aus[k])), f32(aus[k + 1])
            new = int(it * inten * 2)
            packet.append([au, face[au], new, tt])
            face[au] = new
        out.append((scene["expresion"], packet))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("gestures")
    ap.add_argument("behaviour")
    ap.add_argument("recorded")
    args = ap.parse_args()

    with open(args.gestures) as f:
        gestures = yaml.safe_load(f)
    with open(args.behaviour) as f:
        behaviour = yaml.safe_load(f)
    with open(args.recorded) as f:
        got = split_packets(f.read())

    unsendable = []
    for name in sorted(gestures):
        aus = gestures[name]["aus"]
        bad = sorted(set(int(a) for a in aus[0::2]) - BRIDGE_AUS)
        if len(aus) % 2 or bad:
            unsendable.append("%s(%s)" % (name, "odd list" if len(aus) % 2 else "AU " + ",".join(map(str, bad))))
    print("[check] gestos.yaml: %d gestures, %d not sendable by the bridge: %s"
          % (len(gestures), len(unsendable), " ".join(unsendable)))

    exp = expected_packets(gestures, behaviour)
    ok = 0
    for idx, (name, packet) in enumerate(exp):
        rec = got[idx] if idx < len(got) else None
        # floats travel as Python 2 str() of float32 values: compare tt approximately
        match = rec is not None and len(rec) == len(packet) and all(
            r[:3] == p[:3] and abs(float(r[3]) - p[3]) < 1e-4 for r, p in zip(rec, packet))
        ok += match
        print("[check] scene %d %-13s expected %s received %s -> %s"
              % (idx, name, packet, rec, "OK" if match else "MISMATCH"))
    print("[check] %d/%d scenes received as expected (%d packets recorded)" % (ok, len(exp), len(got)))
    return 0 if ok == len(exp) and len(got) == len(exp) else 1


if __name__ == "__main__":
    sys.exit(main())
