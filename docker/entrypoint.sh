#!/bin/bash
# The kinetic ros_entrypoint.sh forwards "$@" to setup.bash, whose _setup_util.py then
# rejects command arguments; source without arguments instead.
set -e
ARGS=("$@")
set --
source /opt/ros/kinetic/setup.bash
source /ws/devel/setup.bash
# ROS 1 has no domain id: map ROS_DOMAIN_ID to a distinct master port.
export ROS_MASTER_URI="http://localhost:$((11700 + ${ROS_DOMAIN_ID:-0}))"
exec "${ARGS[@]}"
