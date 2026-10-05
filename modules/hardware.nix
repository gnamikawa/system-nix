{ lib, ... }:
{
  options.hardware.primaryMonitor = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "desc:Viewteck Co. Ltd. GFV22CB";
    description = ''
      Hyprland monitor selector (as accepted by `monitor =`) identifying the
      host's primary display. The greeter pins this monitor to (0,0) so its
      warm surface lands there rather than on whichever output Hyprland's
      auto-placement puts first. `null` on hosts where the choice is trivial
      (single-display laptops) — the greeter falls back to auto.
    '';
  };

  options.hardware.monitorModes = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    example = {
      "desc:Viewteck Co. Ltd. GFV22CB" = "1920x1080@144.00";
    };
    description = ''
      Hyprland monitor selector to the mode the user session drives that
      output at. The greeter's compositor sets the same mode, so logging in
      hands the display over without a mode change — a change makes the panel
      re-sync and go blank for a moment, which no fade on either side can
      cover. Outputs not named here get `preferred`.

      These repeat the modes in dotfiles-nix's
      hosts/<NAME>/hyprland-outputs.nix, which owns the session's monitor
      rules; change one and the other has to follow.
    '';
  };
}
