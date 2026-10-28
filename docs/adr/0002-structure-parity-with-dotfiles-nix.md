# Structure parity with dotfiles-nix

dotfiles-nix (the home-manager flake this repository consumes) mirrors this
repository's project structure, so that both repos answer "where does X
live?" with the same rule. The twin of this decision lives in dotfiles-nix
as `docs/adr/0002-structure-parity-with-system-nix.md`; a structural change
in either repository should be reflected in the other.

Shared conventions: flat one-concern-one-file `modules/`, `hosts/<NAME>/`
directories for everything host-specific, a canonical-glossary `CONTEXT.md`,
and numbered ADRs in `docs/adr/`. This repository also has a
`modules/default.nix` aggregator and `modules/packages/` for install-only
bundles; dotfiles-nix has neither (its ADR 0014).

Documented deviations on the dotfiles side: `assets/` (out-of-store
symlinked raw configs), `constants/` (theme data via `extraSpecialArgs`),
`modules/sway/` as a directory because it carries an asset tree, `profiles/`
(its standalone profiles, each composed of the one before, with each host
directory choosing its own; its ADR 0014), `devshells/` (the
development-environment catalog, ADR 0004 — user-level and portable, so
this repository deliberately has no analogue), and no `tests/` — this
repository's VM tests already exercise the real host configurations
including dotfiles-nix (see ADR 0001). Dotfiles' *standalone* mode (its
non-NixOS home-manager profiles) is invisible to those VM tests and is
covered by dotfiles' own flake checks instead (its ADR 0003).
