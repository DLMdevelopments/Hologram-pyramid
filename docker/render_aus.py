"""Blender (bpy) script: render the avatar's AU actions offline with Blender Internal.

The eyebrow/eye/mouth AUs of monkey_au.blend are shape keys (SK_AU1, SK_AU2, SK_AU5, ...)
driven by the Y location of armature bones; the Game Engine does not evaluate drivers, so
they are only visible in a regular render. For every action of the file this poses the
armature at the action's peak (frame 10), renders a still and saves it as <outdir>/<AU>.png,
plus <outdir>/neutral.png (frame 0).

Usage: blender -b monkey_au.blend --python render_aus.py -- <outdir>
"""
import os
import re
import sys

import bpy

outdir = sys.argv[sys.argv.index("--") + 1]
scene = bpy.context.scene
scene.render.engine = "BLENDER_RENDER"
scene.render.resolution_x, scene.render.resolution_y = 400, 300
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
arm = bpy.data.objects["Armature"]
if arm.animation_data is None:
    arm.animation_data_create()


def render(name, action, frame):
    arm.animation_data.action = action
    scene.frame_set(frame)
    scene.render.filepath = os.path.join(outdir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("[render_aus] %s (%s @%d)" % (name, action.name, frame))


actions = sorted(bpy.data.actions, key=lambda a: a.name)
render("neutral", actions[0], 0)
for act in actions:
    render("AU" + re.search(r"\d+", act.name).group(0), act, 10)
