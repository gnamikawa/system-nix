# Japanese input guarantee for one host: text typed through fcitx5 and Mozc
# reaches Blender, in a text object's edit mode, in Blender's own text fields
# and in an add-on's modal operator, and deleting what is still being composed
# leaves nothing behind.
host:
{
  hostModules,
  dotfiles,
  pkgs,
  ...
}:
let
  launchBlender = pkgs.writeShellScript "launch-blender-probe" ''
    exec blender --python ${./blender-probe.py} \
      --log-level debug --log ghost.wl.handle.text_input \
      --log-file /tmp/blender-text-input.log
  '';
in
{
  name = "japanese-input-${host}";

  node.pkgsReadOnly = false;

  nodes.machine = {
    imports = hostModules.${host} ++ [ ./carve-out.nix ];

    _module.args.dotfiles = dotfiles;

    virtualisation = {
      memorySize = 4096;
      cores = 2;
      qemu.options = [ "-vga none -device virtio-gpu-pci" ];
    };
  };

  testScript =
    { nodes, ... }:
    let
      password = nodes.machine.users.users.genzo.password;
    in
    ''
      import json
      import re
      from datetime import timedelta

      INPUT_METHOD_EVENT = re.compile(r'\| (preedit_string|commit_string) \(text="(.*?)"')

      SESSION = (
          "XDG_RUNTIME_DIR=/run/user/1000 "
          "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "
          "HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/1000/hypr)"
      )


      def as_genzo(command):
          """Run a shell command as genzo inside the graphical session and return its output."""
          return machine.succeed(f"su - genzo -c '{SESSION} {command}'").strip()


      def blender_state():
          """Read what the probe inside Blender last reported about the active object."""
          return json.loads(machine.succeed("cat /tmp/blender-probe.json"))


      def wait_for_blender_state(key, expected):
          """Wait until the probe reports `expected` under `key`, and fail with what it last saw."""
          def matches(last_chance):
              state = blender_state()
              if last_chance:
                  machine.log(f"Blender's last reported state: {state}")
              return state[key] == expected
          retry(matches, timeout_seconds=30)


      def input_method_events():
          """Every composition and commit Blender received from the compositor, oldest first."""
          log = machine.succeed("cat /tmp/blender-text-input.log")
          return [match.groups() for match in INPUT_METHOD_EVENT.finditer(log)]


      def committed_since(event_count):
          """Everything Mozc committed after the first `event_count` input-method events."""
          return "".join(
              text for kind, text in input_method_events()[event_count:] if kind == "commit_string"
          )


      def composition_emptied_since(event_count):
          """Whether the latest composition reported after `event_count` events is empty."""
          compositions = [
              text for kind, text in input_method_events()[event_count:] if kind == "preedit_string"
          ]
          return bool(compositions) and compositions[-1] == "<null>"


      def wait_for_exactly_the_commits(key, event_count):
          """
          Wait until the probe reports, under `key`, exactly what Mozc committed after
          `event_count` events, and require that Mozc committed something.
          """
          def matches(last_chance):
              committed = committed_since(event_count)
              state = blender_state()
              if last_chance:
                  machine.log(f"Mozc committed {committed!r}; Blender reports {state}")
              return committed != "" and state[key] == committed
          retry(matches, timeout_seconds=30)


      def mozc_is_on():
          """Whether fcitx5 is composing with Mozc for the focused text input."""
          return as_genzo("fcitx5-remote") == "2"


      def turn_mozc_on():
          """Press the user's own trigger key until fcitx5 reports Mozc active."""
          if not mozc_is_on():
              machine.send_key("meta_l-spc")
          retry(lambda _: mozc_is_on(), timeout_seconds=10)


      machine.start()
      machine.wait_for_unit("graphical.target")

      with subtest("login: through the greeter as genzo"):
          machine.wait_until_succeeds(
              "XDG_RUNTIME_DIR=/run/user/988 "
              "HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/988/hypr) "
              "hyprctl layers | grep -Eq 'namespace:[[:space:]]+greeter'"
          )
          def login_through_greeter(last_chance):
              """Type the password, and report whether greetd has opened genzo's session."""
              machine.send_chars("${password}\n")
              machine.sleep(10)
              opened = machine.execute(
                  "journalctl -b -u greetd | grep -q 'session opened for user genzo'"
              )[0] == 0
              if last_chance and not opened:
                  machine.screenshot("greeter_ignored_password")
              return opened
          retry(login_through_greeter, timeout_seconds=90)
          machine.wait_until_succeeds(
              "su - genzo -c 'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active wayland-wm@hyprland.desktop.service'",
              timeout=120,
          )
          machine.wait_until_fails("pgrep -u greeter -f Hyprland", timeout=60)
          machine.wait_until_succeeds("pgrep -u genzo fcitx5", timeout=60)

      try:
          with subtest("blender opens on the probe text object"):
              as_genzo("systemd-run --user --unit=blender-probe ${launchBlender}")
              machine.wait_until_succeeds("test -s /tmp/blender-probe.json", timeout=180)
              wait_for_blender_state("name", "probe")
              # The pointer picks the editor that receives keys; the middle of
              # the window is the 3D viewport in Blender's default layout.
              as_genzo('hyprctl dispatch "hl.dsp.cursor.move({ x = 960, y = 540 })"')
              machine.sleep(2)
              machine.send_key("esc")
              machine.screenshot("blender_ready")

          # Each check compares what Blender ends up with against what Mozc handed it,
          # never against the keys sent: under host load a held key can auto-repeat,
          # which changes the word typed but not whether Blender received it intact.

          with subtest("text field: deleting the whole composition leaves nothing behind"):
              machine.send_key("f2")
              machine.sleep(1)
              turn_mozc_on()
              events_before = len(input_method_events())
              machine.send_chars("asdf")
              machine.sleep(1)
              machine.screenshot("text_field_composing")
              for _ in range(10):
                  if composition_emptied_since(events_before):
                      break
                  machine.send_key("backspace")
                  machine.sleep(timedelta(milliseconds=300))
              machine.screenshot("text_field_after_backspace")
              machine.send_chars("ka")
              machine.sleep(1)
              machine.send_key("ret")
              machine.sleep(1)
              machine.send_key("ret")
              wait_for_exactly_the_commits("name", events_before)

          with subtest("text field: a commit typed straight after its composition lands once"):
              machine.send_key("f2")
              machine.sleep(1)
              turn_mozc_on()
              events_before = len(input_method_events())
              machine.send_chars("sa")
              machine.send_key("ret")
              machine.sleep(1)
              machine.send_key("ret")
              wait_for_exactly_the_commits("name", events_before)

          with subtest("edit mode: the text object receives exactly what Mozc commits"):
              machine.send_key("tab")
              wait_for_blender_state("mode", "EDIT_TEXT")
              turn_mozc_on()
              events_before = len(input_method_events())
              machine.send_chars("nihongo")
              machine.send_key("spc")
              machine.sleep(1)
              machine.screenshot("edit_mode_composing")
              machine.send_key("ret")
              machine.sleep(1)
              machine.send_key("tab")
              wait_for_blender_state("mode", "OBJECT")
              wait_for_exactly_the_commits("text", events_before)

          with subtest("add-on operator: a Python modal operator receives exactly what Mozc commits"):
              as_genzo("touch /tmp/blender-probe-start-operator")
              wait_for_blender_state("operator_running", True)
              turn_mozc_on()
              events_before = len(input_method_events())
              machine.send_chars("nihongo")
              machine.send_key("spc")
              machine.sleep(1)
              machine.screenshot("add_on_operator_composing")
              machine.send_key("ret")
              machine.sleep(1)
              wait_for_exactly_the_commits("operator_text", events_before)
              machine.send_key("esc")
              wait_for_blender_state("operator_running", False)
      finally:
          print(machine.execute("cat /tmp/blender-text-input.log")[1])
    '';
}
