import json
import os

import bpy

STATE_PATH = "/tmp/blender-probe.json"
PROBE_NAME = "probe"


def add_probe_text():
    """Add an empty text object named `probe` and make it the only selected, active object."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    curve = bpy.data.curves.new(PROBE_NAME, "FONT")
    curve.body = ""
    obj = bpy.data.objects.new(PROBE_NAME, curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def active_object_state():
    """Describe the active object: its name, the editing mode, and its text if it has any."""
    obj = bpy.context.view_layer.objects.active
    return {
        "mode": bpy.context.mode,
        "name": obj.name if obj else None,
        "text": obj.data.body if obj and obj.type == "FONT" else None,
    }


def write_state():
    """Write the active object's state to STATE_PATH atomically, and run again shortly."""
    partial_path = STATE_PATH + ".partial"
    with open(partial_path, "w", encoding="utf-8") as state_file:
        json.dump(active_object_state(), state_file, ensure_ascii=False)
    os.replace(partial_path, STATE_PATH)
    return 0.2


def start():
    """Set the scene up once Blender's window exists, then start reporting state."""
    add_probe_text()
    bpy.app.timers.register(write_state)


bpy.app.timers.register(start, first_interval=1.0)
