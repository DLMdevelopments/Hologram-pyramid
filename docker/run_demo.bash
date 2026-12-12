#!/bin/bash
# Headless demo of the Hologram-pyramid avatar pipeline (run inside the image, see Dockerfile).
#  A) ROS expression pipeline: comportamiento.py plays docker/behavior/demo1.yaml ->
#     gestion_gestos.py maps each expression to FACS AUs from cfg/gestos.yaml ->
#     ros_blender_bridge.py sends AU packets over TCP to a recorder standing in for Blender;
#     check_au.py compares them with the packets re-derived from the YAML files.
#  B) Blender side: monkey_au.blend (with its embedded blender_ros.py socket server wired in
#     by docker/wire_blend.py at build time) runs in blenderplayer (Blender 2.79b Game Engine)
#     under Xvfb and is driven with the "s" command that script understands; its log must
#     show the command reaching the AU1 action (screenshots before/after are saved).
#  C) End to end: ros_blender_bridge.py connects to the running Blender scene and the
#     behaviour script is replayed; the Blender log must show the received AU packets.
#  D) Offline render (Blender Internal) of every AU action of the avatar at its peak; each
#     must differ visibly from the neutral face (the AU shape keys are bone-driven).
# Phases run in the order B, C, A, D: the socket server in the .blend binds port 52248 without
# SO_REUSEADDR, so it must not follow the recorder (whose closed port lingers in TIME_WAIT).
# Prints "[demo] RESULT: PASS" (exit 0) or "[demo] RESULT: FAIL" (exit 1).
set -u
BC=/ws/src/Hologram-pyramid/avatar/src/blender_control
DOCK=/ws/src/Hologram-pyramid/docker
BLEND_ORIG="/ws/src/Hologram-pyramid/avatar/src/modelo/modelo mono/monkey_au.blend"
BLEND=/ws/blend/monkey_au_ros.blend
BEHAVIOUR=${BEHAVIOUR:-demo1.yaml}
OUT=${DEMO_OUT:-$(mktemp -d)}
mkdir -p "$OUT"
echo "[demo] outputs in $OUT, ROS_MASTER_URI=$ROS_MASTER_URI"
PIDS=()
cleanup() { for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null; done; wait 2>/dev/null; }
trap cleanup EXIT
FAIL=0

roscore -p "${ROS_MASTER_URI##*:}" > "$OUT/roscore.log" 2>&1 & PIDS+=($!)
for _ in $(seq 30); do rostopic list > /dev/null 2>&1 && break; sleep 1; done

cd "$BC/src" || exit 1   # the nodes read ../cfg and ../behavior relative to the cwd

play_behaviour() {   # $1 = log prefix; bridge must already be running
  python2 ./gestion_gestos.py > "$OUT/$1_gestion_gestos.log" 2>&1 & PIDS+=($!)
  sleep 3
  timeout 60 python2 ./comportamiento.py "$BEHAVIOUR" > "$OUT/$1_comportamiento.log" 2>&1
  echo "[demo] comportamiento.py exit code $?"
  sleep 2
}

echo "[demo] === B) Blender Game Engine scene monkey_au.blend under Xvfb ==="
Xvfb :99 -screen 0 800x600x24 > "$OUT/xvfb.log" 2>&1 & PIDS+=($!)
export DISPLAY=:99
sleep 2
start_blender() {   # $1 = log file
  # run under a pty (script) so the embedded Python prints are line-buffered
  script -qfc "/opt/blender/blenderplayer -w 800 600 0 0 $BLEND" "$1" > /dev/null 2>&1 & PIDS+=($!)
  for _ in $(seq 60); do grep -q "servidor creado" "$1" && return 0; sleep 1; done
  echo "[demo] blenderplayer did not start its socket server"; tail -20 "$1"; return 1
}
stop_blender() {
  pkill -f blenderplayer
  for _ in $(seq 20); do pgrep -f blenderplayer > /dev/null || return 0; sleep 0.5; done
  pkill -9 -f blenderplayer; sleep 1
}
shot() { xwd -root -silent | convert xwd:- "$OUT/$1.png"; }
if start_blender "$OUT/B_blender.log"; then
  sleep 3; shot B_before
  python3 "$DOCK/bge_client.py" s --hold 4 & CL=$!
  sleep 3; shot B_after_s
  wait "$CL"
  stop_blender
  DIFF=$(compare -metric AE "$OUT/B_before.png" "$OUT/B_after_s.png" null: 2>&1)
  echo "[demo] Blender log: $(grep -E 'servidor creado|Cliente conectado|recibido datos: [^[:space:]]|Activar|Estoy en' "$OUT/B_blender.log" | tr -d '\r' | tr '\n' ' ')"
  echo "[demo] pixels changed on screen by the \"s\" (AU1 inner brow) command: $DIFF" \
       "(the Game Engine does not evaluate the bone->shape-key drivers, see D)"
  grep -q "Estoy en AU1" "$OUT/B_blender.log" || { echo "[demo] Blender scene did not react"; FAIL=1; }
else
  FAIL=1
fi

echo "[demo] === C) ROS bridge -> Blender scene ==="
if start_blender "$OUT/C_blender.log"; then
  python2 ./ros_blender_bridge.py > "$OUT/C_bridge.log" 2>&1 & PIDS+=($!); BRIDGE=$!
  play_behaviour C
  sleep 2; shot C_end
  # close the client side first, otherwise the server port stays in FIN_WAIT2 for 60 s
  kill "$BRIDGE" 2>/dev/null; wait "$BRIDGE" 2>/dev/null; pkill -f gestion_gestos.py; sleep 1; stop_blender
  NREC=$(grep -c "recibido datos: \[\[" "$OUT/C_blender.log")
  echo "[demo] Blender received $NREC AU packets from the ROS bridge; first: $(grep -m1 'recibido datos' "$OUT/C_blender.log")"
  echo "[demo] note: the script in monkey_au.blend only acts on \"s\"/\"a\", so these AU lists do not animate this model"
  { grep -q "Cliente conectado" "$OUT/C_blender.log" && [ "$NREC" -ge 1 ]; } || FAIL=1
else
  FAIL=1
fi

echo "[demo] === A) ROS pipeline -> AU packet recorder ==="
python3 "$DOCK/au_recorder.py" "$OUT/A_packets.txt" --duration 25 > "$OUT/A_recorder.log" 2>&1 & REC=$!
sleep 1
python2 ./ros_blender_bridge.py > "$OUT/A_bridge.log" 2>&1 & PIDS+=($!); BRIDGE=$!
play_behaviour A
wait "$REC"
kill "$BRIDGE" 2>/dev/null
grep -h -iE "error|Traceback" "$OUT"/A_*.log | head -5
python2 "$DOCK/check_au.py" "$BC/cfg/gestos.yaml" "$BC/behavior/$BEHAVIOUR" "$OUT/A_packets.txt" || FAIL=1
pkill -f gestion_gestos.py

echo "[demo] === D) offline render of the avatar AU actions ==="
mkdir -p "$OUT/D_render"
/opt/blender/blender -b "$BLEND_ORIG" --python "$DOCK/render_aus.py" -- "$OUT/D_render" 2>&1 | grep render_aus > "$OUT/D_render.log"
NAU=0; NMOV=0
for f in "$OUT"/D_render/AU*.png; do
  [ -f "$f" ] || continue
  PX=$(compare -metric AE "$OUT/D_render/neutral.png" "$f" null: 2>&1); NAU=$((NAU + 1))
  [ "${PX%%.*}" -gt 1000 ] 2>/dev/null && NMOV=$((NMOV + 1))
  printf '[demo] %-5s pixels changed vs neutral: %s\n' "$(basename "$f" .png)" "$PX"
done
echo "[demo] $NMOV/$NAU AU actions visibly deform the avatar"
{ [ "$NAU" -ge 1 ] && [ "$NMOV" -eq "$NAU" ]; } || FAIL=1

if [ "$FAIL" -eq 0 ]; then echo "[demo] RESULT: PASS"; exit 0; fi
echo "[demo] RESULT: FAIL"; exit 1
