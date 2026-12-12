"""Blender (bpy) script: wire the embedded blender_ros.py Game Engine script into the scene.

monkey_au.blend contains the socket-server text block blender_ros.py and the AU action
actuators on the Armature, but the committed file has no Python controller running it (only
Keyboard SPACE -> And -> AU1). This adds an Always sensor in pulse mode -> Python controller
(blender_ros.py) linked to every actuator, and saves the result to a new file; the tracked
.blend is not modified.

Usage: blender -b monkey_au.blend --python wire_blend.py -- <output.blend>
"""
import sys

import bpy

out = sys.argv[sys.argv.index("--") + 1]
arm = bpy.data.objects["Armature"]
text = bpy.data.texts["blender_ros.py"]

bpy.context.scene.objects.active = arm
bpy.ops.logic.sensor_add(type="ALWAYS", name="ros_always", object=arm.name)
bpy.ops.logic.controller_add(type="PYTHON", name="ros_python", object=arm.name)
sensor = arm.game.sensors["ros_always"]
sensor.use_pulse_true_level = True
sensor.tick_skip = 0
ctrl = arm.game.controllers["ros_python"]
ctrl.mode = "SCRIPT"
ctrl.text = text
sensor.link(ctrl)
for act in arm.game.actuators:
    ctrl.link(actuator=act)

print("[wire_blend] linked %s -> %s(%s) -> %s"
      % (sensor.name, ctrl.name, text.name, [a.name for a in arm.game.actuators]))
bpy.ops.wm.save_as_mainfile(filepath=out, copy=True)
print("[wire_blend] saved " + out)
