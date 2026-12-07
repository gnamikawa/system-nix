# Context

Glossary of terms as used in this repository. Definitions here are canonical;
if code or conversation disagrees with this file, one of them is wrong.

## Terms

### System under test (SUT)
The **real host configuration** — the identical module set that
`nixosConfigurations.<host>` is built from, including external inputs
(dotfiles, home-manager, greeter). A stripped-down or synthetic
configuration is *not* the system under test; a guarantee proven against
one says nothing about the real machine.

### Carve-out
A deliberate, minimal, documented test-only deviation from the system
under test, permitted only for things that are **impossible in a VM**
(e.g. a physical GPU) or **unknowable to the test** (e.g. a user's real
password). Anything else diverging between test and real system is a bug
in the tests.

### Guarantee
A behaviour of the system under test that must hold on every host, proven
by a runtime VM test (never by eval-level inspection). The current
guarantees: the system boots (**booted** means the greeter is rendered
and awaiting input — not merely that init ran), a user can log in
**through the greeter**
(the same path used on real hardware, not a shortcut around it), a
terminal emulator can be launched **by the user's own keybinding** (the
real keystroke, not a synthetic exec), the ambient layer's toolkit
resolves **in the user's real login shell** (not merely in the system
closure), the default development environment is active **in every
interactive shell at any working directory** (proven outside `$HOME`,
not just beneath it), a project environment can **layer over** the
default development environment (the project's tool shadows the
default's) and can **remove it entirely** (the default's tools stop
resolving while ambient tools survive — both proven through the real
direnv mechanism in a fixture project, not synthetic PATH edits), plain
`sudo` **inherits the invoking shell's environment** (what the caller's
shell resolves, sudo resolves), each host exposes its selected session-lock
command while retaining only the lock implementations assigned to that host,
Japanese typed through fcitx5 and Mozc **reaches Blender** — in its text
fields, in a text object's edit mode and in an add-on's modal operator that
turns the input method on — exactly once, and deleting a whole
composition leaves nothing behind (proven with the user's own input-method
keybinding and real keystrokes, not by injecting text),
and systemd is healthy
(**healthy** means `systemctl is-system-running` reports `running`,
sampled after the full boot → login → terminal flow has completed; a
unit that fails only in the VM is fixed by an explicit carve-out, never
by weakening this predicate).

### World state
The mutable disk state a configuration runs on top of: home directories,
caches, uid/gid allocations, anything that persists across generations
without being declared. The VM tests always run on a **pristine world** (a
fresh disk image per run), so a guarantee is proven against first-boot
state only; the real hosts run on an **accumulated world** that can drift
(e.g. a reallocated system uid orphaning files — docs/adr/0005). World
state is not a carve-out: carve-outs are deviations we chose, world drift
is a dimension the tests cannot see. Where a guarantee depends on world
state, the state must be either declared (an explicit persistence
allowlist) or made ephemeral so the pristine assumption holds by
construction.

### Test credential
A fake, arbitrary password assigned to the real user account inside a test
VM only (a carve-out). It is fixture data, not a secret: it unlocks nothing
outside a throwaway VM. Real passwords never appear in this repository and
are never needed by a test.

### Host
A named machine this repository configures. Currently `GEN-DPC` (desktop,
NVIDIA GPU) and `GEN-LPC` (laptop). Every guarantee applies to every host.

### Ambient layer
The set of tools present in every interactive shell on every host without
any activation step. It is deliberately **lean**: the interactive CLI
toolkit and system-administration tools only. Compilers, language runtimes,
build toolchains, and library headers are never ambient — they belong to
development environments. The user-level part of the ambient layer is owned
by dotfiles-nix (portable to non-NixOS machines). The system-level part —
the **base system**: tools that exist because they are part of the system
itself, related to hardware, devices, the kernel, and administration — is
owned by this repository.

### Guide-compatibility tool
A tool kept in the ambient layer not because it is habitually used but
because external documentation (guides, tutorials, answers) assumes its
presence — e.g. legacy networking commands that guides still reference.
Keeping one is a deliberate decision with this stated rationale; a tool
that is neither used nor guide-assumed is removed.

### Development environment
A named, activatable set of toolchain packages layered on top of the
ambient layer, defined in dotfiles-nix's devshell catalog. The **default
development environment** is active in **every interactive shell at any
working directory** and contains only cross-language glue (a scripting
interpreter and `make`-grade build glue), never full language toolchains.
Its automatic activation does not make it ambient: unlike the ambient
layer it remains a **removable layer** — identifiable, shadowable, and
strippable per project — whereas ambient tools are never removable.
A **project environment** stacks on top of it, shadows any of its tools,
or removes it entirely (first-class: a project declares removal with one
line, never hand-rolled PATH surgery). **Language environments** (`cpp`,
`rust`, `go`, `node`, …) are self-sufficient — each carries its complete
toolchain rather than a delta — and stack on top of whatever is already
active. Library headers live only in language environments, never in the
ambient layer.
