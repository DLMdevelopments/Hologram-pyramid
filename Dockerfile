# Hologram-pyramid (Loza Matovelle, Marcos, Zalama, Gomez Garcia-Bermejo, IROS 2018:
# "Interaction System Based on an Avatar Projected on a Pyramidal Display").
#
# ROS 1 Kinetic / Ubuntu 16.04 / Python 2.7 (the nodes use Python 2 print statements).
# Three ROS nodes (comportamiento -> gestion_gestos -> ros_blender_bridge) turn a behaviour
# script of facial expressions into FACS action-unit (AU) commands that are sent over TCP
# (localhost:52248) to a Blender Game Engine scene (avatar/src/modelo/modelo mono/monkey_au.blend,
# saved with Blender 2.77). Blender 2.79b (the last release with the Game Engine) is installed
# and run headless as blenderplayer under Xvfb with Mesa software OpenGL. The committed .blend
# never runs its embedded socket-server script (no Python controller); docker/wire_blend.py adds
# one at build time and saves /ws/blend/monkey_au_ros.blend (the tracked file is unchanged).
#
# Build (from the repo root):
#   docker build --progress=plain -t osrr/dlmdevelopments__hologram-pyramid:demo .
# Run the headless demo (about 1 min, CPU only):
#   docker run --rm --name osrr_hologram -e NVIDIA_VISIBLE_DEVICES=void -e ROS_DOMAIN_ID=17 \
#       -v "$PWD/out":/out -e DEMO_OUT=/out osrr/dlmdevelopments__hologram-pyramid:demo
#   -> ends with "[demo] RESULT: PASS" (exit 0) or "[demo] RESULT: FAIL".
# The ROS master listens on port 11700+ROS_DOMAIN_ID. DEMO_OUT (optional) receives the
# logs, the recorded AU packets and before/after screenshots of the avatar.
# Interactive shell: docker run --rm -it ... osrr/dlmdevelopments__hologram-pyramid:demo bash
FROM ros:kinetic-ros-base-xenial

SHELL ["/bin/bash", "-c"]
ENV DEBIAN_FRONTEND=noninteractive PYTHONUNBUFFERED=1

# The ROS apt key shipped in the 2016-era base image has expired; refresh it.
RUN rm -f /etc/apt/sources.list.d/ros*.list \
 && apt-get update && apt-get install -y --no-install-recommends curl ca-certificates gnupg \
 && curl -sSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key -o /usr/share/keyrings/ros-archive-keyring.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros/ubuntu xenial main" > /etc/apt/sources.list.d/ros1.list \
 && apt-get update && apt-get install -y --no-install-recommends \
      build-essential python-yaml python3 \
      ros-kinetic-message-generation ros-kinetic-message-runtime ros-kinetic-std-msgs \
      bzip2 xvfb x11-apps imagemagick libgl1-mesa-dri libglu1-mesa libxi6 libxrender1 \
      libxxf86vm1 libxfixes3 libxkbcommon0 libsm6 \
 && rm -rf /var/lib/apt/lists/*

# Blender 2.79b (Game Engine / blenderplayer), checksum-pinned.
ARG BLENDER_URL=https://download.blender.org/release/Blender2.79/blender-2.79b-linux-glibc219-x86_64.tar.bz2
ARG BLENDER_SHA256=43824a4e0b0c6de6fa34ff224eec44c1cc9f26a95f6f3c8c2558d1c05704183c
RUN curl -sSL "$BLENDER_URL" -o /tmp/blender.tar.bz2 \
 && echo "$BLENDER_SHA256  /tmp/blender.tar.bz2" | sha256sum -c - \
 && mkdir -p /opt/blender && tar xjf /tmp/blender.tar.bz2 -C /opt/blender --strip-components=1 \
 && rm /tmp/blender.tar.bz2 && test -x /opt/blender/blenderplayer

# Catkin workspace with the three packages (avatar_msg, avatar_srv, blender_control).
COPY . /ws/src/Hologram-pyramid
# The repository has no behavior/ folder although comportamiento.py reads ../behavior/<file>.yaml;
# install the demo behaviour script there. The node scripts are not executable in git.
RUN BC=/ws/src/Hologram-pyramid/avatar/src/blender_control \
 && mkdir -p "$BC/behavior" && cp /ws/src/Hologram-pyramid/docker/behavior/*.yaml "$BC/behavior/" \
 && chmod +x "$BC"/src/*.py /ws/src/Hologram-pyramid/docker/*.sh /ws/src/Hologram-pyramid/docker/*.bash \
 && source /opt/ros/kinetic/setup.bash && cd /ws && catkin_make 2>&1 | tail -15 \
 && test -f /ws/devel/lib/python2.7/dist-packages/avatar_msg/msg/_AUlist.py \
 && mkdir -p /ws/blend \
 && /opt/blender/blender -b "/ws/src/Hologram-pyramid/avatar/src/modelo/modelo mono/monkey_au.blend" \
      --python /ws/src/Hologram-pyramid/docker/wire_blend.py -- /ws/blend/monkey_au_ros.blend 2>&1 | grep wire_blend \
 && test -f /ws/blend/monkey_au_ros.blend

RUN useradd -m -u 1000 demo && chown -R demo:demo /ws
USER demo
WORKDIR /ws
ENTRYPOINT ["/ws/src/Hologram-pyramid/docker/entrypoint.sh"]
CMD ["/ws/src/Hologram-pyramid/docker/run_demo.bash"]
