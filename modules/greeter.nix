# greeter.nix — how the login screen is launched.
#
# dotfiles-nix ships the screen itself as a bin (its packages.greeter, an AGS
# surface built rather than run from live source). Everything about how that
# bin reaches the seat — the compositor under it, the user it runs as, what
# that user is allowed to do — is decided here, because the greeter user's
# state is this repository's problem (greeter-state.nix, docs/adr/0005).
#
# Replaces sysc-greet, which was a whole third-party greeter carrying its own
# module, its own preference store, and a session picker for the one session
# this machine has.

{
  config,
  lib,
  pkgs,
  greeterPackage,
  ...
}:

let
  # The same Hyprland the user session runs, so the greeter cannot be left
  # behind on an older compositor by a partial update.
  hyprland = config.programs.hyprland.package;

  # The screen exits the moment a session starts, and greetd hands the seat
  # over only once this whole process tree is gone — so the compositor's only
  # job is to run the screen and then follow it out.
  #
  # systemd-cat is not decoration: greetd gives its session the seat's VT for
  # stdio, and the screen is drawing on that VT, so anything it prints lands
  # under the compositor where no one can read it. A login screen that dies
  # has to say why somewhere survivable, and journald is the only such place
  # before a user session exists.
  #
  # The identifier is a hint, not a promise. Making stderr a journal stream is
  # what matters — GJS notices that and writes its entries to the journal
  # directly, tagged from its own program name, so the screen's lines arrive
  # under `gjs` rather than `greeter`. Grep the journal for the message, never
  # for this tag.
  #
  # The dispatcher is spelled as Lua because the compositor's config is Lua
  # (greeterConf below): a Lua-configured Hyprland takes `hyprctl dispatch` as
  # a Lua expression, and the old bare `exit` would leave the compositor
  # running with nothing on it and greetd waiting on it forever.
  session = pkgs.writeShellScript "greeter-session" ''
    ${config.systemd.package}/bin/systemd-cat --identifier=greeter ${lib.getExe greeterPackage}
    ${hyprland}/bin/hyprctl dispatch 'hl.dsp.exit()'
  '';

  # The greeter's warm surface has to land on the primary display, but this
  # Hyprland instance has no monitors.conf: without a per-host pin,
  # auto-placement puts whichever connector Hyprland enumerates first at (0,0)
  # and the screen appears on the wrong seat. The greeter code identifies
  # primary as "monitor at (0,0)" (common/monitors.ts's findPrimaryMonitor,
  # shared with the session lock), so making that contract hold here is what
  # puts the screen where it should be.
  #
  # Each output also runs at the mode the session will ask for
  # (hardware.monitorModes). The session's compositor starts the moment this
  # one exits, and an output that has to change mode between the two goes
  # blank while the panel re-syncs — the one part of the handover that the
  # fade to black on this side cannot hide.
  monitorRule =
    output: position:
    ''hl.monitor({ output = "${output}", mode = "${
      config.hardware.monitorModes.${output} or "preferred"
    }", position = "${position}", scale = 1 })'';

  primary = config.hardware.primaryMonitor;

  primaryRule = lib.optionalString (primary != null) (monitorRule primary "0x0");

  modeRules =
    builtins.attrNames config.hardware.monitorModes
    |> builtins.filter (output: output != primary)
    |> map (output: monitorRule output "auto")
    |> lib.concatStringsSep "\n";

  # Cursor theme for the greeter's compositor. dotfiles-nix's user session
  # picks Adwaita at 24 via home-manager (theme.nix), but the greeter user
  # gets none of that — with no XCURSOR_THEME set, Hyprland falls back to
  # its built-in placeholder (a small blue two-pronged shape) rather than
  # anything a first-time visitor recognises as a pointer. Setting the env
  # here matches what the user's compositor uses; environment.systemPackages
  # below puts the theme where XCURSOR_PATH can find it.
  cursorEnv = ''
    hl.env("XCURSOR_THEME", "Adwaita")
    hl.env("XCURSOR_SIZE", "24")
  '';

  # A compositor with one client, no wallpaper, and nothing to configure
  # beyond the shared hardware slice.
  #
  # Lua, and named `.lua`, on purpose: Hyprland picks its config parser from
  # the file's extension, and 0.56 answers a `.conf` with an error overlay
  # announcing that the format goes away in 0.57 — a banner across the login
  # screen today and no login screen at all after that update. The user
  # session's config is already Lua (dotfiles-nix, assets/home/.config/hypr).
  greeterConfText = ''
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
    ${modeRules}
    ${primaryRule}
    ${cursorEnv}
    hl.config({
      animations = {
        enabled = false,
      },

      misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        -- Pure black, not the default 0x111111: the screen covers only the
        -- primary output, so this is what every other output shows — and
        -- what the primary shows once the screen has faded out on login.
        -- The VT and the session's first frames are black too, so the
        -- handover lands black-to-black on every output.
        background_color = 0xff000000,
      },
    })

    hl.on("hyprland.start", function()
      hl.exec_cmd("${session}")
    end)
  '';
  greeterConf = pkgs.writeText "greeter-hyprland.lua" greeterConfText;
in
{
  # Cursor theme referenced by cursorEnv above. Landed in the system profile
  # so the greeter compositor can find it under /run/current-system/sw/share/
  # icons/ — the greeter user has no ~/.icons to fall back to.
  environment.systemPackages = [ pkgs.adwaita-icon-theme ];

  services.greetd = {
    enable = true;
    # The user is greetd's own default, `greeter`; greeter-state.nix pins its
    # uid and owns its home.
    #
    # start-hyprland, not Hyprland: 0.55 expects to be started through its
    # watchdog and says so on the screen when it isn't, which put an error
    # banner on the login screen. The watchdog is also the behaviour we want
    # here — it exits when Hyprland exits cleanly (the greeter's normal end)
    # and restarts it when it doesn't, so a compositor crash puts the login
    # screen back rather than leaving a black VT with greetd waiting on a
    # process tree that will never do anything. Everything after `--` is
    # forwarded to Hyprland (start-hyprland --help).
    #
    # greetd attaches this whole tree's stdout and stderr to the seat VT.
    # Until Hyprland grabs the VT for graphics, anything start-hyprland or
    # Hyprland's own init prints to that VT flashes onto the login screen as
    # text before the compositor covers it. systemd-cat rewires those streams
    # to journald so nothing lands on the VT; start-hyprland is otherwise
    # untouched and keeps supervising Hyprland with its exit behaviour intact.
    settings.default_session.command = "${config.systemd.package}/bin/systemd-cat --identifier=greeter-compositor ${hyprland}/bin/start-hyprland -- --config ${greeterConf}";
  };

  # The screen reads the session's command out of
  # /run/current-system/sw/share/wayland-sessions/hyprland-uwsm.desktop rather
  # than baking a uwsm store path, so it stays correct across uwsm updates
  # without a rebuild of its own. That directory is linked into the system
  # path by the uwsm module, which desktop.nix turns on via
  # programs.hyprland.withUWSM — nothing extra is needed here, but the
  # dependency is real: drop uwsm and the greeter has no session to start.

  # The two power verbs on the screen. logind would put an interactive
  # authentication prompt in front of both, and at the login screen there is
  # nobody logged in to answer it. Hibernate is included where sysc-greet's
  # equivalent rule covered only power-off and reboot: this screen offers
  # hibernate, and this machine hibernates by design (hibernation.nix).
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "greeter" &&
          (action.id == "org.freedesktop.login1.power-off" ||
           action.id == "org.freedesktop.login1.hibernate")) {
        return polkit.Result.YES;
      }
    });
  '';
}
