---
venue: IROS
year: 2018
repo: DLMdevelopments__Hologram-pyramid
url: https://github.com/DLMdevelopments/Hologram-pyramid
commit: 8eb8cd7
paper: Interaction System Based on an Avatar Projected on a Pyramidal Display
languages: Python
ros: ROS 1 Kinetic
upstream_docker: none
replication_files: Dockerfile, docker/entrypoint.sh, docker/run_demo.bash, docker/behavior/demo1.yaml, docker/au_recorder.py, docker/check_au.py, docker/bge_client.py, docker/wire_blend.py, docker/render_aus.py
base_image: ros:kinetic-ros-base-xenial
gpu_required: "no"
data: synthetic
demo: "ROS expression pipeline (comportamiento -> gestion_gestos -> ros_blender_bridge) plays a 7-scene behaviour script into the bundled Blender Game Engine avatar (blenderplayer 2.79b under Xvfb) and into a verifying recorder; avatar AU actions rendered offline"
run_command: docker build -t osrr/dlmdevelopments__hologram-pyramid:demo . && docker run --rm -e NVIDIA_VISIBLE_DEVICES=void -e ROS_DOMAIN_ID=17 osrr/dlmdevelopments__hologram-pyramid:demo
result: partial
result_detail: "7/7 scenes of the synthetic behaviour script turned into exactly the expected AU packets; Blender scene receives all 7 over TCP but its embedded script only reacts to 's'/'a' (AU1 action triggered, no visible change in the Game Engine); 7/7 AU actions visibly deform the avatar in offline renders; 9/32 gestures unsendable by the bridge; paper user studies not reproducible"
fixes: refreshed expired ROS Kinetic apt key; Blender 2.79b (last with Game Engine) pinned by sha256; missing behavior/demo1.yaml written from the comportamiento.py format; Python controller for the embedded blender_ros.py added to a build-time copy of monkey_au.blend (committed scene never runs it); blenderplayer run under a pty for unbuffered logs; demo phase order and client-first shutdown to avoid EADDRINUSE (scene socket lacks SO_REUSEADDR); own entrypoint mapping ROS_DOMAIN_ID to master port
image_size: 1.6 GB
build_minutes: 1
work_minutes: 75
date: "2026-12-12"
---

## Summary

ROS 1 + Blender system that animates a virtual head with FACS action units (AUs) for
projection on a pyramidal "hologram" display (Loza Matovelle, Marcos, Zalama, Gomez
Garcia-Bermejo, IROS 2018). The three ROS nodes build and run unchanged on Kinetic and produce
exactly the AU packets their YAML configuration implies. The bundled Blender scene is an early
prototype: its socket-server script is not wired to any logic brick, it only understands the
single characters `s`/`a` (not the AU lists the ROS bridge sends), and its brow/eye/mouth AUs
are bone-driven shape keys that the Game Engine does not evaluate. With the script wired in a
build-time copy of the scene, the full ROS -> TCP -> Blender chain runs headless and the AU1
action fires on `s`. Offline renders show that all 7 AU actions deform the face. The behaviour
script the README uses (`demo1.yaml`) was never committed, so a synthetic one is used. The paper's
evaluation (user studies on gesture recognition and valence/arousal) cannot be reproduced.
Result: **partial**.

**Paper identification.** The index had no title, URL or DOI. The README heading is "Interaction
system based on an avatar projected on a pyramidal display" and describes a 3D virtual head on a
pyramidal display controlled through ROS. A web search for that title finds the IROS 2018 paper
"Interaction System Based on an Avatar Projected on a Pyramidal Display" by David Loza Matovelle,
Samuel Marcos, Eduardo Zalama and Jaime Gomez Garcia-Bermejo (pp. 3943-3948,
DOI 10.1109/IROS.2018.8593740; DBLP conf/iros/MatovelleMZG18; UVa repository handle 10324/38616).
Its abstract says the package is available in a public GitHub repository. Two more matches:
the GitHub account name DLM = David Loza Matovelle, and the package.xml maintainer is "david"
(the stale setup files show `/home/david/avatar`). The repo was created on 2018-03-01, before
IROS 2018. Confidence: high. (The paper PDF was behind bot protection and was not read.)

## Repository

- Single commit 8eb8cd7 (2018-03-13), Python 2, catkin workspace `avatar/src`:
  `avatar_msg` (msgs `expresion`, `AUlist`, `center_face`, `decir`), `avatar_srv` (empty),
  `blender_control` (nodes in `src/`, `cfg/gestos.yaml` with 32 expressions/visemes).
- `avatar/src/modelo/modelo mono/monkey_au.blend` (Blender 2.77, Game Engine): rigged Suzanne,
  7 AU actions (AU1, AU2, AU20, AU40, AU41, AU51, AU52), shape keys SK_AU1/2/5/10/12/27 driven by
  bone Y locations, and the text block `blender_ros.py` (TCP server on 127.0.0.1:52248).
- No Dockerfile, no tests, no behaviour files, no data. The README's launch commands reference
  `nodes/`, but the scripts live in `src/` and are not executable.

## Steps

1. Read the code. Data flow: `comportamiento.py` reads `../behavior/demo1.yaml` and publishes
   `topic_expresion`; `gestion_gestos.py` looks the expression up in `../cfg/gestos.yaml` and
   publishes `topic_au`; `ros_blender_bridge.py` turns AU pairs into
   `[[au, previous, int(it*intensity*2), tt], ...]` strings over TCP. Paths are relative to the
   cwd, so the nodes are run from `blender_control/src`. `behavior/` is missing from the repo.
2. Dockerfile: `ros:kinetic-ros-base-xenial` with the ROS apt key refreshed (same method as
   other Kinetic replications), `python-yaml`, `message_generation`, Xvfb, Mesa, imagemagick.
   Blender 2.79b tarball (143 MB, sha256-pinned). catkin_make built avatar_msg on the first try.
   Non-root user `demo`.
3. Wrote `docker/behavior/demo1.yaml` (7 scenes: neutra_1, sorpresa_1, miedo_1 + extra AU51,
   sorpresa_enc, visema_o, miedo_enc, dormido_1) using the format read by `comportamiento.py`.
   Wrote `au_recorder.py` (TCP server standing in for Blender) and `check_au.py`. The checker
   re-derives the expected packets from the YAML files using the bridge's rules, with float32
   rounding and the persistent `rostro` state. First run: phase A gave 7/7 scenes OK.
   `check_au.py` also found that 9 of the 32 gestures cannot be sent: they use AUs missing from
   the bridge's `rostro` table, which raises a KeyError in the callback (e.g. AU6/7/11/55/1001/4600),
   or have an odd-length list (alegria_1).
4. Blender: blenderplayer started and rendered under Xvfb/llvmpipe, but port 52248 was never
   opened (`Connection refused`). Inspecting the scene with `blender -b --python` showed that the
   only logic is Keyboard(SPACE) -> And -> AU1 action. The text block `blender_ros.py` exists but
   no Python controller runs it. Fix: `docker/wire_blend.py` adds an Always (pulse) sensor ->
   Python controller (`blender_ros.py`) linked to all 7 actuators and saves
   `/ws/blend/monkey_au_ros.blend` at build time. The tracked file is not modified.
5. With the script wired, no log lines appeared: embedded Python stdout is block-buffered and the
   process was killed before it flushed. Fix: run blenderplayer under `script -qfc` (pty). After
   that the log shows `servidor creado`, `Cliente conectado`, `recibido datos: s`,
   `Activar sorpresa`, `Estoy en AU1`.
6. The `s` command gave 0 changed pixels on screen. Testing without `_thread` also gave 0.
   Inspection: the mesh's vertex groups are only cuello/cabeza/boca, and brows/eyes/mouth are
   shape keys driven by bone Y location. The Game Engine does not evaluate drivers, so AU1 moves
   a bone that deforms nothing in blenderplayer. Added `render_aus.py`: an offline Blender
   Internal render of each action at frame 10 vs frame 0. All 7 actions visibly change the face
   (brows up, eyes, mouth open/down, head turn left/right).
7. Integration problems in `run_demo.bash`: the scene's server socket binds without
   SO_REUSEADDR, so starting it after the recorder failed with `OSError: [Errno 98] Address already in use`
   (followed by `TypeError: 'OSError' object is not subscriptable` in its error handler). The
   recorder also failed after the scene had been killed while the bridge was still connected
   (server port in FIN_WAIT2). Fixes: phase order B, C, A, D; stop the bridge and wait for it
   to exit before stopping blenderplayer; bind retry in the recorder.
8. Final runs (two consecutive, about 50 s each): `[demo] RESULT: PASS`. Image 1.6 GB, build
   about 1 min. pyflakes reports nothing for `docker/*.py`.

## Result

```
[demo] === B) Blender Game Engine scene monkey_au.blend under Xvfb ===
[bge_client] sent 's'
[demo] Blender log: servidor creado Cliente conectado recibido datos: s Activar sorpresa Estoy en AU1
[demo] pixels changed on screen by the "s" (AU1 inner brow) command: 0 (the Game Engine does not evaluate the bone->shape-key drivers, see D)
[demo] === C) ROS bridge -> Blender scene ===
[demo] comportamiento.py exit code 0
[demo] Blender received 7 AU packets from the ROS bridge; first: recibido datos: [[0, 1, 10, 1.0]]
[demo] note: the script in monkey_au.blend only acts on "s"/"a", so these AU lists do not animate this model
[demo] === A) ROS pipeline -> AU packet recorder ===
[demo] comportamiento.py exit code 0
[check] gestos.yaml: 32 gestures, 9 not sendable by the bridge: alegria_1(odd list) alegria_enc(AU 6,11) disgusto_1(AU 7,1001) disgusto_enc(AU 7,55,1001) enfado_1(AU 6) enfado_enc(AU 6) guinio_boca(AU 4600) tristeza_1(AU 6,7) tristeza_enc(AU 6,7,10,55)
[check] scene 0 neutra_1      expected [[0, 1, 10, 1.0]] received [[0, 1, 10, 1.0]] -> OK
[check] scene 1 sorpresa_1    expected [[1, 1, 10, 1.0], [2, 1, 4, 1.0], [5, 1, 10, 1.0], [9, 1, 10, 1.0], [27, 1, 6, 1.0]] received [...] -> OK
[check] scene 2 miedo_1       expected [[1, 10, 8, 1.5], [2, 4, 3, 1.5], [15, 1, 8, 1.5], [5, 10, 8, 1.5], [51, 1, 4, 1.5]] received [...] -> OK
...
[check] scene 6 dormido_1     expected [[45, 1, 10, 2.0], [54, 1, 10, 2.0]] received [[45, 1, 10, 2.0], [54, 1, 10, 2.0]] -> OK
[check] 7/7 scenes received as expected (7 packets recorded)
[demo] === D) offline render of the avatar AU actions ===
[demo] AU1   pixels changed vs neutral: 17361
[demo] AU2   pixels changed vs neutral: 17844
[demo] AU20  pixels changed vs neutral: 17838
[demo] AU40  pixels changed vs neutral: 16773
[demo] AU41  pixels changed vs neutral: 17420
[demo] AU51  pixels changed vs neutral: 17303
[demo] AU52  pixels changed vs neutral: 16457
[demo] 7/7 AU actions visibly deform the avatar
[demo] RESULT: PASS
```

With `-v <out>:/out -e DEMO_OUT=/out` the run also writes all node logs, the recorded packet
stream, blenderplayer screenshots (`B_before.png`, `B_after_s.png`, `C_end.png`) and the
renders `D_render/{neutral,AU*}.png`.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/DLMdevelopments__Hologram-pyramid.git
cd DLMdevelopments__Hologram-pyramid
docker build --progress=plain -t osrr/dlmdevelopments__hologram-pyramid:demo .
mkdir -p out && chmod 777 out
docker run --rm --name osrr_hologram -e NVIDIA_VISIBLE_DEVICES=void -e ROS_DOMAIN_ID=17 \
    -v "$PWD/out":/out -e DEMO_OUT=/out osrr/dlmdevelopments__hologram-pyramid:demo
```

CPU only; no GPU and no downloads at run time (Blender is fetched during the build). Use another
behaviour file with `-e BEHAVIOUR=<file>.yaml` after adding it to `docker/behavior/`.

## Limitations / notes

- The behaviour script is synthetic: the README's `demo1.yaml` was never committed.
- The released Blender scene does not match the ROS code. The committed scene never runs its
  socket script (wired here in a copy). The script parses only `s`/`a`, so the bridge's AU lists
  are received and printed but animate nothing. The scene has only 7 of the AUs used in
  `gestos.yaml`. The brow/eye/mouth AUs depend on drivers that the Game Engine ignores. The
  animated avatar the paper describes (shape keys + bones driven per AU, the face used in the
  experiments) is not in the repository. Only the AU rig of this prototype is shown, by offline
  rendering.
- 9 of 32 gestures in `gestos.yaml` (all `alegria`, `enfado`, `tristeza`, `disgusto` variants and
  `guinio_boca`) crash the bridge callback with a KeyError and are never sent.
- No graphical teleoperation interface, pyramid back-projection rendering (four views) or
  user-study material is in the repo. The paper's evaluation cannot be reproduced.
- Blender 2.79b instead of 2.77 (the file version): same Game Engine API. The scene loads and
  runs without errors.
- Upstream bugs left as found: after the client disconnects, `blender_ros.py` prints
  "recibido datos: " every tick; its socket error handler raises TypeError on Python 3
  (`msg[0]`); no SO_REUSEADDR.
