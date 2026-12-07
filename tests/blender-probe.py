import json
import os

import bpy

STATE_PATH = "/tmp/blender-probe.json"
START_OPERATOR_PATH = "/tmp/blender-probe-start-operator"
PROBE_NAME = "probe"

operator_state = {"running": False, "text": ""}


class PROBE_OT_type_with_input_method(bpy.types.Operator):
    """Take text from the input method in a Python modal operator, as add-ons do."""

    bl_idname = "probe.type_with_input_method"
    bl_label = "Type With Input Method"

    def invoke(self, context, event):
        """Turn the input method on for this window and start collecting what it commits."""
        operator_state["running"] = True
        operator_state["text"] = ""
        self.window = context.window
        self.window.ime_begin(self.window.width // 2, self.window.height // 2)
        context.window_manager.modal_handler_add(self)
        return {"RUNNING_MODAL"}

    def modal(self, context, event):
        """Collect committed input-method text; stop on Escape outside a composition."""
        if event.type == "IME_COMPOSITE":
            operator_state["text"] += event.ime_result
            return {"RUNNING_MODAL"}
        if event.type == "ESC" and event.value == "PRESS":
            self.window.ime_end()
            operator_state["running"] = False
            return {"FINISHED"}
        return {"RUNNING_MODAL"}


def start_operator_when_asked():
    """Start the probe operator over the 3D viewport once the test creates START_OPERATOR_PATH."""
    if not os.path.exists(START_OPERATOR_PATH):
        return 0.2
    os.remove(START_OPERATOR_PATH)
    window = bpy.context.window_manager.windows[0]
    area = next(area for area in window.screen.areas if area.type == "VIEW_3D")
    region = next(region for region in area.regions if region.type == "WINDOW")
    with bpy.context.temp_override(window=window, area=area, region=region):
        bpy.ops.probe.type_with_input_method("INVOKE_DEFAULT")
    return 0.2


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
        "operator_running": operator_state["running"],
        "operator_text": operator_state["text"],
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
    bpy.utils.register_class(PROBE_OT_type_with_input_method)
    bpy.app.timers.register(write_state)
    bpy.app.timers.register(start_operator_when_asked)


bpy.app.timers.register(start, first_interval=1.0)
