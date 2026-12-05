# mao-shell — Development Tasks

> Central task tracking document for the incremental development of mao-shell.

## 1. Purpose

This document tracks actionable development work, dependencies, priorities, validation requirements and task completion.

It works together with `ROADMAP.md`:

- `ROADMAP.md` defines the project's development direction and major milestones.
- `TASKS.md` defines the current actionable work and its status.
- `CHANGELOG.md` records implemented changes and project history.

This document follows the project's progressive planning strategy.

Only the active phase should contain a detailed implementation task breakdown. Future phases remain unplanned until they are ready to begin.

## 2. Task Management Principles

All tasks must follow these principles:

- Tasks must be concrete, actionable and independently verifiable whenever possible.
- Each task must have a clear objective and completion criteria.
- Dependencies must be identified before implementation.
- Validation must be appropriate to the task's risk and impact.
- Completed tasks must have supporting validation evidence where applicable.
- Tasks must not be marked complete merely because implementation has finished.
- Existing project specifications and architectural decisions must be respected.
- Unplanned scope expansion must be avoided.
- The task list must reflect the actual repository state.

## 3. Task Status

Use the following statuses consistently.

| Status | Meaning |
|---|---|
| `PENDING` | Not started. |
| `IN_PROGRESS` | Currently being implemented. |
| `BLOCKED` | Cannot proceed because of an unresolved dependency or issue. |
| `VALIDATION` | Implementation is complete and undergoing validation. |
| `COMPLETED` | Acceptance criteria have been satisfied and required validation has passed. |
| `CANCELLED` | Explicitly removed from the project scope. |

A task must not be marked `COMPLETED` while required validation remains outstanding.

## 4. Priority Levels

| Priority | Meaning |
|---|---|
| `CRITICAL` | Required to protect project integrity, security or essential functionality. |
| `HIGH` | Required for the active milestone or a major dependency. |
| `MEDIUM` | Important but does not immediately block progression. |
| `LOW` | Useful improvement that can be deferred. |

Priority must reflect actual project impact, not implementation convenience.

## 5. Task Format

Every actionable task should use this structure:

```markdown
## P0-001 — Task title

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** None

**Description:**

What must be accomplished.

**Acceptance criteria:**

- [ ] Verifiable requirement.

**Validation:**

- Required checks.

**Evidence:** Validation report or relevant artifact, when applicable.

**Notes:** Relevant implementation decisions or limitations (optional).
```

The heading carries the task ID.

Use stable task IDs. Do not reuse IDs after a task has been cancelled or removed.

## 6. Overall Phase Status

The following table provides a high-level overview of project progression.

| Phase | Name | Planning status | Progress |
|---|---|---|---|
| P0 | Project Foundation | COMPLETED | 100% (7 of 7 tasks) |
| P1 | Core Architecture | COMPLETED | 100% (8 of 8 tasks) |
| P2 | Shell Foundation | COMPLETED | 100% (9 of 9 tasks) |
| P3 | System Integrations | COMPLETED | 100% (12 of 12 tasks) |
| P4 | Core User Experience | IN PROGRESS | 79% (23 of 29 tasks) |
| P5 | Visual Refinement | NOT PLANNED | — |
| P6 | mao Assistant | NOT PLANNED | — |
| P7 | Reliability and Optimization | NOT PLANNED | — |
| P8 | Installation and Release | NOT PLANNED | — |

Progress percentages must reflect completed tasks in the relevant phase, not estimated effort or elapsed time.

A phase must not be treated as complete until its milestone requirements in `ROADMAP.md` have been satisfied.

---

# 7. Completed Phase — P0: Project Foundation

**Objective:** Establish a reproducible, organized and validated foundation for mao-shell development.

**Phase status:** COMPLETED (2026-11-30). Phase 1 is planned in §8.

## P0-001 — Inspect the Development Environment

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** None

**Description:**

Inspect the existing Arch Linux development environment and identify the installed tools and relevant runtime dependencies.

**Acceptance criteria:**

- [x] Installed Quickshell version is identified.
- [x] Relevant Qt and QML runtime versions are identified.
- [x] Wayland and Hyprland environment are verified.
- [x] Available development and validation tools are inventoried.
- [x] Missing dependencies are documented.
- [x] No packages are installed or system configuration modified without authorization.

**Validation:**

- Verify the availability and versions of required executables.
- Confirm the current desktop session and runtime environment.
- Record relevant compatibility limitations.

**Evidence:** Environment inspection report (2026-11, read-only, no changes made):

- Quickshell 0.3.2-1 (Arch package), `/usr/bin/qs`. Linked to Qt6 (Quick, Qml, Wayland Client, Widgets, Network). No instance running. `qs list` reports no `shell.qml` in the default config path.
- Qt 6.12.0: `qt6-base-6.12.0-3`, `qt6-declarative-6.12.0-4`, `qt6-wayland-6.12.0-1`. Note: `qmllint --version` prints `1.0`, which is the tool's own version, not the Qt version.
- Session: Wayland (`XDG_SESSION_TYPE=wayland`), `XDG_CURRENT_DESKTOP=Hyprland`, kernel 7.2.14-arch1-1.
- Hyprland 0.57.0-3, reached through `hyprctl`. One monitor, HDMI-A-1, 3440x1440@59.999 Hz, scale 1. A top reserved area of 39 px is present; its source was not identified.
- Tools present: wallust 3.5.2, qmllint (qt6-declarative), ShellCheck 0.11.0, cava 1.0.0, flameshot 14.0.0, hyprlock 0.9.7, dunst 1.13.2, cliphist 0.7.0, wl-clipboard 2.3.0, yay 13.1.0, PipeWire 1.6.10, WirePlumber 0.5.18, BlueZ 5.87, NetworkManager 1.58.1, grim 1.5.0, slurp 1.5.0.
- Missing: `checkupdates` (pacman-contrib). This affects the non-root update check (COMPONENT_SPECS §17), to be resolved in Phase 3.
- Limitations: no Quickshell API has been verified yet; that belongs to P0-003.

**Notes:** The system is updated often, so the versions above are a snapshot. Later tasks recheck the versions they depend on instead of treating this list as current. Recheck on 2026-11-30: Hyprland 0.57.2, kernel 7.3.5, Quickshell still 0.3.2. The active Hyprland configuration is `~/.config/hypr/hyprland.lua`; `hyprland.conf` beside it is the old autogenerated file.

## P0-002 — Inspect and Establish Repository Structure

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P0-001

**Description:**

Inspect the existing repository and establish the initial directory structure according to the project's architecture and documentation.

**Acceptance criteria:**

- [x] Existing files and directories have been inspected.
- [x] Project structure is consistent with `DESIGN_PATTERNS.md`.
- [x] Application entry point location is established.
- [x] Core, services, features and reusable UI responsibilities have clear locations.
- [x] Documentation and development tooling locations are established.
- [x] No existing user data or unrelated configuration is overwritten.

**Validation:**

- Inspect the resulting directory tree.
- Verify that each directory has a defined responsibility.
- Identify unnecessary duplication or premature abstractions.

**Evidence:** Repository structure review. The repository tree was listed (`find`, excluding `.git`). Current content matches the documented scope: root documents, `.opencode/skills/`, `docs/validation/` (empty) and configuration files. No source directories exist yet, which is intentional: DESIGN_PATTERNS §20 creates directories only when the phase that needs them begins.

**Notes:** The canonical layout is defined in `DESIGN_PATTERNS.md` §20 (audit finding S-01). `shell.qml` is created in P0-003, and `scripts/` in P0-005.

## P0-003 — Establish the Minimal Quickshell Entry Point

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P0-001, P0-002

**Description:**

Create the initial Quickshell entry point and verify that the application can load a minimal QML shell.

**Acceptance criteria:**

- [x] The application entry point is established as `shell.qml`.
- [x] The minimal QML structure follows the installed Quickshell API.
- [x] The shell loads without QML errors.
- [x] Application startup and shutdown behave correctly. Startup and shutdown verified in a second isolated run, see Evidence.
- [x] The initial implementation does not introduce unnecessary features.
- [x] The existing desktop session remains usable during development.

**Validation:**

- Launch the minimal shell.
- Inspect startup logs.
- Verify clean shutdown.
- Check for QML warnings and runtime errors.

**Evidence:** Initial runtime validation report (isolated test, Nov 2026):

- `shell.qml` at the repository root: `import Quickshell` and an empty `ShellRoot {}`. `ShellRoot` is exported as `Quickshell/ShellRoot 0.0` in `/usr/lib/qt6/qml/Quickshell/quickshell-core.qmltypes`. `qmllint shell.qml` reported no warnings.
- Isolated runtime: a nested Hyprland 0.57.0 started from `/tmp/opencode/mao-dev/hyprland.lua` (`config ok` from `--verify-config`), inside the user's Wayland session. Its own socket was `wayland-2`. Quickshell ran with `qs -p` on `wayland-2` and reported "Configuration Loaded". `qs list` showed the instance on `wayland-2`.
- Log: no QML errors. One Qt warning about registering the application ID with the desktop portal, which does not affect this test.
- The user's session was not touched: the outer Hyprland (`HDMI-A-1`) stayed on the same monitor, and Quickshell never ran on `wayland-1`.
- Stopping: Quickshell was ended with SIGTERM, then the nested Hyprland with SIGTERM. Both PIDs were checked against their command lines first. Afterwards `wayland-2` was gone.
- Clean shutdown (second run, same isolation): `qs kill --pid` stopped the instance, and the log ends with `Exiting due to IPC request.` The nested Hyprland was then stopped with SIGTERM.
- Not verified: visual output (an empty `ShellRoot` shows no surface), and multi-monitor behaviour. Neither is required by the acceptance criteria.
- Note: `/tmp/opencode/mao-dev/hyprland.conf` is a leftover from an invalid first attempt (hyprlang syntax; 0.57 uses Lua). It is not used.

## P0-004 — Establish Development Conventions

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P0-002

**Description:**

Establish practical development conventions for source files, naming, imports, code organization and Git workflow.

**Acceptance criteria:**

- [x] Naming conventions are consistent.
- [x] QML and JavaScript conventions are documented or referenced.
- [x] File organization follows the established architecture.
- [x] Git practices avoid committing temporary or generated files unnecessarily.
- [x] Existing agent instructions are consistent with the project conventions.

**Validation:**

- Review conventions against `AGENTS.md` and `DESIGN_PATTERNS.md`.
- Verify that the conventions are practical for the current repository.

**Evidence:** Development conventions review, documented in `DESIGN_PATTERNS.md` §21.

- Checked against AGENTS §5 (structure), §6 (JavaScript), §17 (checks), §19 (commits) and §26 (authorization). No contradictions found.
- Checked against the current repository: `shell.qml` (entry point, an exception fixed by AGENTS §5), root documents and the skills. All match §20 and §21.
- Found and fixed during review: the PascalCase rule for QML files conflicted with `shell.qml`, so an explicit exception was added. The `qml-component` skill's naming note now points to §21.1.
- Validation tooling (§21.5) belongs to P0-005 and is not claimed here.

## P0-005 — Establish Basic Validation Tooling

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P0-001, P0-002

**Description:**

Identify and establish the initial validation commands and procedures for the project.

**Acceptance criteria:**

- [x] Available QML validation options are identified.
- [x] Basic syntax and runtime checks are documented.
- [x] Application launch validation is repeatable.
- [x] Logging and diagnostic procedures are documented.
- [x] Validation commands do not require unnecessary system modifications.

**Validation:**

- Execute the available checks against the initial project.
- Verify that errors can be identified and reported.
- Document limitations of the available tooling.

**Evidence:** Validation tooling run on 2026-11-30 (Hyprland 0.57.2, Quickshell 0.3.2, Qt 6.12.0). Procedure: `docs/validation/VALIDATION_STRATEGY.md`.

- Added `scripts/check.sh` (static checks; `--runtime` adds the runtime check) and `scripts/run-nested.sh` (isolated nested Hyprland). Both support `--dry-run`, and both dry runs printed their plan without starting anything.
- QML validation: `/usr/bin/qmllint` is the Qt 5 tool (`qt5-declarative`); the Qt 6 tool is `/usr/lib/qt6/bin/qmllint` 6.12.0. Warnings exit 0 by default, so `--max-warnings 0` is used.
- `scripts/check.sh --runtime 8` on the repository: 5 passed, 0 failed (qmllint, `bash -n` ×2, ShellCheck, runtime). The runtime check started a nested Hyprland on `wayland-2`, Quickshell logged `Configuration Loaded`, ran 8 s with no QML errors, stopped through `qs kill --pid` (`Exiting due to IPC request.`), and the nested Hyprland stopped on SIGTERM. No log directory was left behind.
- Errors are detected (negative test on a scratch copy outside the repository): a `ShellRoot { foo: 1 }` file failed qmllint (`missing-property`) and the runtime check (`ERROR: Failed to load configuration ... Cannot assign to non-existent property "foo"`). A script with a syntax error failed `bash -n` and ShellCheck. Exit status was 1 in both cases, and no process was left running.
- The user's session was not touched: the outer Hyprland (PID 963, `HDMI-A-1`) kept running throughout. No packages were installed and no configuration was changed.
- Limitations recorded in `VALIDATION_STRATEGY.md` §6: shared session D-Bus, no visual or multi-monitor check, no JavaScript test runner, needs a Wayland session.

**Notes:** This replaces the P0-003 procedure, whose config lived in `/tmp/opencode/mao-dev/` and was lost. P0-003's `qmllint` result came from the Qt 5 tool; `shell.qml` now also passes the Qt 6 `qmllint`.

## P0-006 — Establish Repository Hygiene

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P0-002

**Description:**

Prepare the repository for controlled development and version tracking.

**Acceptance criteria:**

- [x] `.gitignore` covers appropriate temporary and generated files.
- [x] Project documentation is included in version control.
- [x] No secrets, credentials or personal data are committed.
- [x] Repository changes are reviewable.
- [x] The working tree is checked before and after significant changes.

**Validation:**

- Inspect tracked and untracked files.
- Review ignore rules.
- Check for accidentally included sensitive data.

**Evidence:** Repository hygiene review (2026-11-30).

- Tracked files (`git ls-files`): the root documents, `LICENSE`, `.gitignore`, `opencode.json`, `CLAUDE.md`, `shell.qml`, `ai_docs/skills/` (4 skills), the `.claude/skills` symlink, `scripts/` (2 scripts, executable) and `docs/validation/VALIDATION_STRATEGY.md`. Every project document is tracked. There are no untracked files. The only ignored file is `.claude/settings.local.json`.
- Ignore rules checked with `git check-ignore -v`: editor temporaries, `*.log`, validation evidence images and logs, `.opencode/node_modules/`, `.qmlls.ini` and Claude Code local files. `CLAUDE.local.md` was added. Runtime logs are written to `$XDG_RUNTIME_DIR`, outside the repository.
- Secrets scan over the full history (`git log -p --all`) for API keys, tokens, passwords, private keys and cloud key prefixes: no matches apart from documentation text (design tokens and security rules). Personal data: commits carry the author's Git identity, and `opencode.json` contains the local username in two deny-rule paths (`/home/mao/...`). Both are accepted; neither is a credential.
- Reviewability: 13 commits, each one logical change with an `Add:`/`Fix:`/`Feat:` prefix (AGENTS §19). No commit carries AI attribution trailers.
- Working tree: `git status` is checked before each change and before each commit (AGENTS §26).

**Notes:** `master` is 3 commits ahead of `origin/master`. Pushing requires explicit authorization (AGENTS §26).

## P0-007 — Phase 0 Review and Completion

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P0-001, P0-002, P0-003, P0-004, P0-005, P0-006

**Description:**

Perform a final review of the project foundation and verify that all Phase 0 objectives have been achieved.

**Acceptance criteria:**

- [x] All required Phase 0 tasks are completed.
- [x] The minimal Quickshell application launches successfully.
- [x] Development and validation procedures are documented.
- [x] Repository structure is consistent with project architecture.
- [x] No unresolved critical blockers remain.
- [x] Relevant documentation has been updated.
- [x] Phase completion is recorded.

**Validation:**

- Perform a clean validation run.
- Review repository structure and development procedures.
- Review all Phase 0 evidence.
- Confirm that Phase 1 prerequisites are satisfied.

**Evidence:** Phase 0 completion report (2026-11-30).

- Tasks: P0-001 to P0-006 are `COMPLETED`, each with recorded evidence.
- Clean validation run: the working tree was clean before the run. `scripts/check.sh --runtime 10` gave 5 passed, 0 failed (qmllint, `bash -n` ×2, ShellCheck, runtime). In the runtime check `shell.qml` loaded in a nested Hyprland, ran 10 s without QML errors and stopped cleanly.
- Procedures: development conventions are in `DESIGN_PATTERNS.md` §21; validation, logs and limitations are in `docs/validation/VALIDATION_STRATEGY.md`.
- Structure: the repository tree (`find`, excluding `.git`) matches `DESIGN_PATTERNS.md` §20. Only directories with content exist; the others remain reserved.
- ROADMAP Phase 0 completion criteria:
  - Structure established and documented (§20).
  - Entry point loads (runtime check).
  - Environment verified (P0-001, rechecked 2026-11-30).
  - Basic validation available (P0-005).
  - No modifications to the user's desktop configuration.
- Blockers: none critical. Open items carried forward, none of which blocks Phase 1:
  - The shared session D-Bus in dev runs. It must be solved before the notification server or tray (Phase 3).
  - `checkupdates` is missing (Phase 3).
  - Stopping dunst requires authorization (Phase 3).
  - The pending decisions in `COMPONENT_SPECS.md` §37.
- Phase 1 prerequisites: there is a loading entry point, repeatable validation, a defined structure for `services/theme/` and `services/config/`, and Wallust 3.5.2 is installed. Its output format is inspected when Phase 1 is planned.

---

# 8. Completed Phase — P1: Core Architecture

**Objective:** Build the architectural foundation that every later feature depends on: bootstrap and lifecycle, configuration, theme with Wallust, core UI primitives and multi-monitor handling (`ROADMAP.md` Phase 1).

**Phase status:** COMPLETED (2026-12-01). Released as `v0.1.0` together with Phase 0. Phase 2 is planned in §9.

**Planning inputs** (inspected 2026-11-30, read-only):

- Quickshell 0.3.2 provides the types this phase needs:
  - `Singleton`, `Scope`, `Variants`, `LazyLoader`, `PersistentProperties` and `Reloadable` (`Quickshell`).
  - `FileView`, `JsonAdapter`, `Process` and `IpcHandler` (`Quickshell.Io`).
  - `ShellScreen` through `Quickshell.screens`.
- Qt 6 `QtTest` and `/usr/lib/qt6/bin/qmltestrunner` are installed, so QML and JavaScript unit tests are possible.
- Wallust 3.5.2 generates only the templates configured in `~/.config/wallust/wallust.toml`: Hyprland, rofi, waybar and sddm. It writes no pywal-style `colors.json`. Its cache in `~/.cache/wallust/<hash>/` is internal and undocumented.
- The palette is regenerated by `~/.config/hypr/scripts/wallust_colors.sh` (`wallust run <wallpaper> -s`). The scheme is `dark16`.
- Decision (user, 2026-11-30): mao-shell reads its palette from its own JSON template. One template entry is added to `wallust.toml`, with a backup and the user's authorization. This is the only allowed change to Wallust's configuration (`AGENTS.md` §7, `COMPONENT_SPECS.md` §41).

**Task order:** P1-001 → P1-002 → (P1-003, P1-004 in parallel) → P1-005 → (P1-006, P1-007) → P1-008.

## P1-001 — Test Infrastructure for Services and Logic

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P0-005

**Description:**

Add a unit-test runner for QML and JavaScript logic so that services (configuration validation, palette mapping) can be tested without a running shell.

**Acceptance criteria:**

- [x] `tests/` holds QtTest test files, run with Qt 6 `qmltestrunner`.
- [x] `scripts/check.sh` runs the tests and reports PASS/FAIL like the other checks.
- [x] A failing test makes `check.sh` exit non-zero.
- [x] Tests run offscreen and do not open windows or touch the user's session.
- [x] `docs/validation/VALIDATION_STRATEGY.md` documents how to add and run tests.

**Validation:**

- Run a passing test and a deliberately failing test; check the exit status.

**Evidence:** Test infrastructure run on 2026-11-30 (Qt 6.12.0, QtTest 6.12.0).

- `scripts/check.sh` now runs `QT_QPA_PLATFORM=offscreen qmltestrunner -silent -input tests/`. On the repository: 5 passed, 0 failed. The unit-test step ran `tests/tst_harness.qml`, with 4 test functions passing including `initTestCase` and `cleanupTestCase`. One of them asserts that the platform is `offscreen`.
- Negative test on a scratch copy outside the repository: a `compare(1, 2)` test was reported as `FAIL!`, the unit-test check failed, and `check.sh` exited 1.
- Probe: `qmltestrunner` finds `tst_*.qml` recursively, exits 1 on any failure, and can import project `.js` files by relative path. It cannot import `Quickshell` (`plugin "quickshell-coreplugin" not found`).
- Consequence recorded in `DESIGN_PATTERNS.md` §21.2 and `VALIDATION_STRATEGY.md` §3: logic under test goes in `.js` files next to its service, and Quickshell-dependent behaviour is covered by the runtime check.

## P1-002 — Application Bootstrap, Lifecycle and Logging

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-001

**Description:**

Define how `shell.qml` starts services and modules, isolates module failures, distinguishes development and production modes, and logs.

**Acceptance criteria:**

- [x] `shell.qml` starts services first and loads modules through a loader, so a module that fails to load does not stop the shell (AGENTS §14).
- [x] Development mode is distinguished without changing production configuration. Development mode gives verbose logs; production mode keeps them restrained (AGENTS §16). *Scope note:* development mode is the `run-nested.sh` launch with `--log-rules "mao.*.debug=true"`. No in-shell mode flag was added, because nothing needs one yet (`DESIGN_PATTERNS.md` §21.6).
- [x] The logging convention is documented in `DESIGN_PATTERNS.md`: categories per service or module, levels, and what never goes into logs.
- [x] The service conventions are documented in `DESIGN_PATTERNS.md` §7: singleton pattern, status properties, and initialization order.
- [x] Hot reload keeps working after the change.

**Validation:**

- `check.sh --runtime` passes.
- A deliberately broken test module is reported in the log while the shell keeps running.

**Evidence:** Bootstrap validation on 2026-11-30 (Quickshell 0.3.2, Hyprland 0.57.2).

- Added `core/ModuleLoader.qml`, the new `core/` infrastructure directory (`DESIGN_PATTERNS.md` §20). `shell.qml` loads modules from a `{ name, path }` list through `Instantiator` and `ModuleLoader` and logs under `mao.shell`.
- `scripts/check.sh --runtime 6`: 6 passed, 0 failed.
- Isolation (scratch copy with a working and a broken module):
  - The broken module was logged as `WARN mao.core.modules: module "broken" failed: ...Broken.qml:2:8: Cannot assign to non-existent property "nonexistent"`.
  - The working module still logged `active`, and Quickshell still reported `Configuration Loaded`.
  - `run-nested.sh --check` now fails on any unexpected `WARN`/`ERROR` line, so the check failed (exit 1) as intended.
- Development mode: with `--log-rules "mao.*.debug=true"` the `DEBUG mao.core.modules: loading module ...` lines appear. Without it only `info` and above appear.
- Hot reload:
  - Quickshell does not watch files loaded with `Qt.createComponent`. Editing a module file alone did not reload, with or without a literal `Qt.resolvedUrl`.
  - `ModuleLoader` now watches the module root file with `FileView` (`watchChanges: Quickshell.watchFiles`) and calls `Quickshell.reload(false)`.
  - Verified: an edit from `good v1` to `good v2` logged `module "good" changed, reloading`, `Reloading configuration...`, `Configuration Loaded`, then `good v2`.
- Findings recorded:
  - `qmllint` cannot resolve `import qs.*`, so `check.sh` generates the qmldir layout that Quickshell's tooling VFS uses.
  - Directories with hyphens cannot be imported as `qs.*`. Modules are loaded by path, so `modules/control-center/` remains valid; services, components and core never use hyphens (`DESIGN_PATTERNS.md` §21.2).
- Limitation: inside a module, only the root file is watched for hot reload.

## P1-003 — Configuration Service

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-002

**Description:**

Implement `services/config/` as the single owner of persistent configuration (`DESIGN_PATTERNS.md` §5, `COMPONENT_SPECS.md` §34.1).

**Acceptance criteria:**

- [x] Defaults live in `config/defaults.json` in the repository. User overrides live in `$XDG_CONFIG_HOME/mao-shell/config.json`, outside the code directory (the location is recorded in `DESIGN_PATTERNS.md` §5).
- [x] Merged values are exposed to modules as read-only properties, and changes are made through the service API only.
- [x] The configuration carries a version number, and a migration hook exists even if it has no migrations yet.
- [x] Invalid JSON or invalid values are rejected per key, fall back to defaults, are logged, and never crash the shell.
- [x] Writes are debounced and avoid unnecessary disk writes. The file is never left half-written.
- [x] External edits to the user file are picked up at runtime.
- [x] Missing user file: the shell starts with defaults and does not create files until a setting changes.

**Validation:**

- Unit tests for merging, validation, fallback and migration.
- Runtime check with a missing, a valid and a corrupt user file, using a temporary `XDG_CONFIG_HOME` so the real one is not touched.

**Evidence:** Configuration service validation on 2026-11-30 (Quickshell 0.3.2).

- **Files:**
  - `services/config/ConfigService.qml`: a singleton with `FileView` for the defaults and the user file, a debounce `Timer` and an `IpcHandler` with target `config`.
  - `services/config/configLogic.js`: pure logic.
  - `config/defaults.json`: version 1, with `accessibility.reducedMotion` and `accessibility.highContrast` (`COMPONENT_SPECS.md` §34.8). These are the settings Phase 1 consumes.
- **Unit tests:** `tests/services/config/tst_configLogic.qml`, with 20 tests covering parse, merge (per-key type fallback, unknown keys, no shared references), migrate (no-op, missing version, steps, missing step, newer version), getPath/setPath (rejections, input not mutated) and serialize. All pass.
- **Integration test:** `tests/integration/config-service.sh`, with 28 checks, all passing. It runs the shell headless with a temporary `XDG_CONFIG_HOME`, driven over IPC:
  - **Missing user file:** status `ready` with defaults and no file created.
  - **Writes:**
    - A valid `set` writes only the override and `version`.
    - Unknown settings, wrong types and groups are rejected.
    - Three quick `set` calls produce exactly one write, and the last value wins.
  - **External edits:**
    - Picked up, and a removed override returns to its default.
    - Unknown keys do not degrade the status and are kept on write.
  - **Invalid user files:**
    - A wrong type gives `degraded`, falls back for that key only and keeps the valid sibling.
    - A corrupt file gives `degraded`, the defaults are used, `set` is refused and the file is left byte-for-byte unchanged.
    - Version 99 gives `degraded` and `set` is refused; version 0 gives `no migration from version 0`.
  - **Recovery:** deleting the file returns the status to `ready`.
- `scripts/check.sh` now also runs `tests/integration/*.sh`: 7 passed, 0 failed. `run-nested.sh --check 5`: PASS, with `mao.services.config: ready (user config: missing)`.
- The user's real `~/.config/mao-shell/` was checked before and after every run and does not exist.
- **Findings and fixes:**
  - `FileView` cannot watch a file whose parent directory does not exist. After the service's first write creates the directory, the watch is re-armed (`watchChanges` toggled in `onSaved`). Without this, external edits were not detected; the integration test caught it.
  - qmllint reported `ConfigService not declared as singleton in qmldir`, because it reads the qmldir of the linted file's own directory. `check.sh` now lints files in importable directories through the generated `qs/` tree.
- **Not verified:** the backup written before a migrated file is saved, because no migration exists yet. The logic is unit-tested; the file path runs the first time a migration is added.
- **Limitation:** a `config.json` created by hand in a `~/.config/mao-shell/` that did not exist at startup is not noticed until the next reload (`DESIGN_PATTERNS.md` §5).

## P1-004 — Theme Service and Semantic Tokens

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-002

**Description:**

Implement `services/theme/` with the semantic tokens of `DESIGN_PATTERNS.md` §1, using the documented fallback palette, without Wallust yet.

**Acceptance criteria:**

- [x] Every token group from `DESIGN_PATTERNS.md` §1 is exposed: colours, spacing, shape, typography, animation, opacity.
- [x] The fallback palette is documented and is the only literal colour source (`COMPONENT_SPECS.md` §8.2).
- [x] Reduced-motion and high-contrast inputs can override tokens. The accessibility settings themselves are read from the config service once P1-003 is done.
- [x] Token changes propagate to consumers without a restart.

**Validation:**

- Unit tests for token completeness and overrides.
- `qmllint` clean.

**Evidence:** Theme service validation on 2026-11-30.

- **Files:**
  - `services/theme/ThemeService.qml`: a singleton exposing all tokens as typed read-only properties, plus `IpcHandler` target `theme`.
  - `services/theme/themeLogic.js`: colour maths, `FALLBACK_PALETTE`, the palette mapping and the non-colour tokens.
  - The mapping rules are documented in `DESIGN_PATTERNS.md` §1, Implementation.
- **Unit tests:** `tests/services/theme/tst_themeLogic.qml`, 17 tests, all passing:
  - Colour maths: hex, mix, alpha, WCAG contrast, hue.
  - Palette validation and normalisation.
  - Every colour role and every non-colour token is present.
  - Contrast on the fallback palette and on a real Wallust `dark16` palette from this system, with and without high contrast: text and muted text at least 4.5:1, every indicator at least 3:1.
  - Status colours land near their target hues on the fallback palette.
  - Overrides: reduced motion sets durations to 0, and high contrast changes muted text, borders, opacity and blur. An invalid palette falls back, and the shared base tokens are not mutated.
- **Integration test:** `tests/integration/theme-service.sh`, 19 checks, all passing, headless.
  - Startup with the fallback palette: `ready (palette: fallback)`, surface `#16161c`.
  - `config set accessibility.reducedMotion true` sets the theme durations to 0 at runtime, and `false` restores 220.
  - `highContrast true` makes muted text equal to text, surface opacity 1 and blur off; `false` restores the original muted colour.
  - An external edit of the config file propagates to the tokens.
- `qmllint` is clean. `scripts/check.sh --runtime 5`: 11 passed, 0 failed. The user's `~/.config/mao-shell/` still does not exist.
- The integration-test helpers were moved to `tests/integration/lib/common.sh`, and `config-service.sh` now uses them.
- **Not covered:** a visual check of the colours. There is no visible surface until P1-006. The non-colour values are initial values for Phase 5.

## P1-005 — Wallust Palette Integration

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-003, P1-004

**Description:**

Feed the theme service from Wallust through a mao-shell JSON template, and map the raw colours to semantic roles (`DESIGN_PATTERNS.md` §6, `COMPONENT_SPECS.md` §8.2).

**Acceptance criteria:**

- [x] The template source is kept in the repository. The exact path is recorded in `DESIGN_PATTERNS.md` §20.
- [x] One `[templates]` entry is added to `~/.config/wallust/wallust.toml` after showing the exact change, with a backup and the user's authorization. No other Wallust file is changed.
- [x] The theme service watches the generated JSON and maps `background`, `foreground` and `color0`–`color15` to semantic roles with a documented mapping.
- [x] The palette transition is animated, or applied instantly with reduced motion.
- [x] If the JSON is missing or invalid, the fallback palette is used, the problem is logged, and the shell keeps running.
- [x] Text/background contrast is checked against the mapped palette.

**Validation:**

- Unit tests for mapping, invalid input and contrast.
- Run `wallust run <wallpaper> -s` while the shell is running in `run-nested.sh`, with the user's agreement because it changes the real palette, and verify that the colours update.

**Evidence:** Wallust integration validated on 2026-11-30 (Wallust 3.5.2, Quickshell 0.3.2, Hyprland 0.57.2).

- The template `config/wallust/mao-shell.json` was rendered with Wallust 3.5.2 using a temporary `--config-dir`, on the current wallpaper. Output: valid JSON with the current palette (`background` `#202121`).
- `md5sum` confirmed that `~/arch-dotfiles/wallust/wallust.toml` and the generated Hyprland colours were unchanged.
- `ThemeService` reads `$XDG_CACHE_HOME/mao-shell/wallust.json`, watches it, falls back on a missing or invalid file, and animates colour changes. The palette directory is created at startup so the watch works before Wallust's first run.
- Unit tests: 20 in `tst_themeLogic.qml` (48 in total, all passing), now including alpha blending, transition blending, palette-file parsing, and contrast on this system's current palette.
- Integration test `theme-service.sh` adds:
  - **Wallust palette:** a palette written there gives `ready (palette: wallust)` and the surface reaches the palette background. A changed palette is picked up. Invalid or incomplete files give `degraded` with the fallback. A removed file returns to the fallback.
  - **Transitions:** intermediate colours are seen during a palette change, and none appear with reduced motion.
  - **Isolation:** the user's mao-shell directories were not created. Stable over 3 consecutive runs.
- Fixed during the task: the integration tests used the real `XDG_CACHE_HOME`, and one run created an empty `~/.cache/mao-shell/`. It was removed (it was empty), the tests now use a temporary cache, and every test now fails if a user mao-shell directory appears.
- **Authorized change applied (user decision, 2026-11-30):**
  - `~/.config/wallust` is a symlink to `~/arch-dotfiles/wallust`.
  - Backup: `~/arch-dotfiles/wallust/wallust.toml.bak-mao-shell-20261130` (verified identical with `cmp` before the edit).
  - Change: three lines appended to `[templates]` (a comment, `mao-shell.template = 'mao-shell.json'` and `mao-shell.target = '~/.cache/mao-shell/wallust.json'`), shown with `diff`. A new file `templates/mao-shell.json` was copied from `config/wallust/mao-shell.json`.
  - No other Wallust file was changed. The changes are left uncommitted in the user's dotfiles repository.
- **Live check:**
  - `run-nested.sh --check 14` was started, and after 6 s `wallust run <current wallpaper> -s` was run.
  - Wallust templated `mao-shell` to `~/.cache/mao-shell/wallust.json`. The running shell logged `palette source: wallust` and rebuilt its tokens without a restart. The runtime check passed.
  - The other generated templates (Hyprland, rofi, waybar, sddm) were rewritten with identical content (`md5sum -c` OK). Waybar was not restarted.
- **Contrast:** the live palette (`background` `#202121`) is the `currentSystem` palette in the unit tests: text and muted text at least 4.5:1, indicators at least 3:1, all passing.
- **Follow-up fix:** the missing-palette message was logged twice at startup (initial load, then the reload after the directory is created). It is now logged once per switch to the fallback.
- `scripts/check.sh`: 10 passed, 0 failed.
- **Note:** the template in `~/arch-dotfiles/wallust/templates/` is a copy and must be kept in sync with `config/wallust/mao-shell.json`. The installer (Phase 7) takes over that step.

## P1-006 — Core UI Primitives

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P1-004

**Description:**

Create the smallest set of reusable components that Phase 2 needs, consuming theme tokens only (`DESIGN_PATTERNS.md` §2, `qml-component` skill).

**Acceptance criteria:**

- [x] A themed surface container and a themed text element exist in `components/`, with documented properties.
- [x] Interactive primitives are not added until Phase 2 needs them.
- [x] No hardcoded colours, spacing or radii.
- [x] Each component is visually checked in a nested run.

**Validation:**

- `qmllint` clean.
- Unit tests for property behaviour where it is logic.
- Manual visual check documented.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0).

- **Components:**
  - `components/panels/Surface.qml` (`elevated`, `bordered`, `translucent`, `padding`).
  - `components/text/TextLabel.qml` (`size`, `tone`, `mono`), with its variant mapping in `components/text/textLogic.js`.
  - Documented in their header comments and in `DESIGN_PATTERNS.md` §2. Every colour, size, radius and spacing value is a `ThemeService` token. The only literal is the 1 px border width.
- **Structure:** `components/text/` added to `DESIGN_PATTERNS.md` §20.
- **Unit tests:** `tests/components/text/tst_textLogic.qml` covers the size and tone mapping and the rejection of unknown and inherited keys.
- **Visual check:**
  - `scripts/run-nested.sh --check 6 --dev-module tests/visual/ComponentPreview.qml --screenshot ~/.local/share/mao-shell/evidence/p1-006-preview.png` passed, with the live Wallust palette.
  - The screenshot was reviewed. The four sizes, three tones, mono digits and right elision are correct. The base, elevated and bordered surfaces are distinct, radii and padding are consistent, and the translucent surface shows the background through it while its text stays opaque.
- **Finding:** Quickshell only registers `qs.<dir>` modules that `shell.qml` reaches through imports. The first run failed with `module "qs.components.panels" is not installed`. `shell.qml` now imports both component directories (`DESIGN_PATTERNS.md` §21.2).
- **Tooling:**
  - `run-nested.sh` gained `--dev-module` and `--screenshot`.
  - `shell.qml` loads `MAO_SHELL_DEV_MODULE` (relative `.qml` path, no `..`) as an extra module.
  - Qt's `QWaylandTextInputv3::disableSurface` warning is now known noise (`VALIDATION_STRATEGY.md` §6).
- `scripts/check.sh`: 10 passed, 0 failed.
- **Not covered:**
  - The warning for an unknown variant was not exercised at runtime; its mapping is unit tested.
  - High contrast and text scaling were not checked visually. Text scaling has no configuration key yet.

## P1-007 — Multi-Monitor Discovery and Lifecycle

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-002

**Description:**

Create per-monitor shell scopes that follow monitor connection, disconnection and geometry changes (AGENTS §10, `DESIGN_PATTERNS.md` §11).

**Acceptance criteria:**

- [x] One scope per `ShellScreen` through `Variants` over `Quickshell.screens`. No hardcoded monitor names or coordinates.
- [x] A monitor that is added gets its scope, and a monitor that is removed has its scope destroyed without errors or leaks.
- [x] Scale and geometry changes are exposed to the scope.
- [x] `run-nested.sh` can add and remove virtual outputs on the nested instance only, to test hotplug.

**Validation:**

- Runtime hotplug test in the nested Hyprland: add an output, remove it, change its scale, and check the logs and the scope count.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `core/ScreenScopes.qml` (`Variants` over `Quickshell.screens`, IPC target `screens`) and `core/ScreenScope.qml`. Created in `shell.qml`.
  - Documented in `DESIGN_PATTERNS.md` §11 and §20.
- **Hotplug mechanism, verified by hand first:**
  - `hyprctl -i <nested instance> output create headless <NAME>` and `output remove <NAME>` work on the nested instance.
  - The scale changes with `hyprctl -i <nested instance> eval 'hl.monitor({ ... scale = 1.5 })'`, because the config is Lua.
  - Every call passes the nested instance signature explicitly. The user's Hyprland was not touched.
- **Automated test:** `scripts/run-nested.sh --check 4 --hotplug` passed, and `check.sh --runtime` now includes it.
  - It ran three add/remove cycles of `MAO-TEST-1`.
  - The scope count went 1 → 2 → 1 in every cycle.
  - At scale 1.5 the scope reported a logical size of 1280x720 and a device pixel ratio of 2.
  - Exactly three `added` and three `removed` log lines appeared.
  - There were no warnings or errors, and the shell stopped cleanly.
- **Findings:**
  - Qt's `devicePixelRatio` is the integer output scale, because Hyprland advertises 1.5 rounded up to 2. The scope therefore exposes `devicePixelRatio`, not a fractional `scale`.
  - A destroyed scope no longer has its screen object, so it logged an empty name. The name is now kept from creation.
- `scripts/check.sh --runtime 5`: 11 passed, 0 failed.
- **Not covered:**
  - Physical monitor hotplug and orientation (transform) changes. Orientation is exposed and logged, but not tested.
  - No surfaces are placed on scopes yet; that starts with the first per-monitor module in Phase 2.

## P1-008 — Phase 1 Review and Completion

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-001 to P1-007

**Description:**

Verify the ROADMAP Phase 1 completion criteria and record the phase as complete.

**Acceptance criteria:**

- [x] All P1 tasks are completed with evidence.
- [x] ROADMAP Phase 1 completion criteria are verified one by one.
- [x] Critical architectural decisions are recorded in `DESIGN_PATTERNS.md` or `COMPONENT_SPECS.md` §41.
- [x] `check.sh --runtime` passes on a clean tree.
- [x] Phase 2 prerequisites are confirmed.

**Validation:**

- Clean validation run and review of all P1 evidence.

**Evidence:** Phase 1 completion report (2026-12-01; Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Tasks:** P1-001 to P1-007 are `COMPLETED`, each with recorded evidence.
- **Clean validation run:** the working tree was clean at `9d8b321`. `scripts/check.sh --runtime 10` gave 11 passed, 0 failed:
  - qmllint (13 QML, 3 JS), `bash -n` ×5, ShellCheck.
  - Unit tests (4 files) and both integration tests.
  - The runtime check with the three-cycle hotplug test.
- **Regression check:** `run-nested.sh --check 4 --dev-module tests/visual/ComponentPreview.qml` passed after the P1-007 changes.
- **Static audit:**
  - No literal colours outside `FALLBACK_PALETTE`. `Surface` uses `Qt.rgba` only to apply `surfaceOpacity` to a theme colour.
  - The only external process is the theme service's `mkdir -p`, called with an argument array.
  - IPC targets: `config`, `theme` and `screens`. Only `config` writes, and it validates every key.
- **ROADMAP Phase 1 completion criteria:**
  - *Shared services have clear responsibilities:* `ConfigService` and `ThemeService` follow the service convention (`DESIGN_PATTERNS.md` §7: status, errorString, singleton, logic in `.js`).
  - *Configuration and theme systems are centralized:* persistent settings go only through `ConfigService` (§5), and visual tokens only through `ThemeService` (§1). Wallust feeds the theme through the authorized template (§6).
  - *UI components consume consistent semantic tokens:* `Surface` and `TextLabel` use only `ThemeService` tokens (P1-006).
  - *Monitor discovery and lifecycle handling work reliably:* one scope per screen, with hotplug and scale changes tested automatically (P1-007).
  - *The architecture supports incremental feature development:*
    - Modules load in isolation through `ModuleLoader`.
    - Development modules load with `--dev-module`.
    - Components and services are importable through `qs`.
  - *Critical architectural decisions are documented:* `DESIGN_PATTERNS.md`:
    - §1: theme implementation.
    - §2: components.
    - §5: config implementation.
    - §6: Wallust.
    - §7: service convention and module loading.
    - §11: screen scopes.
    - §21.2: `qs` import registration.
    - §21.6: logging.
    - `COMPONENT_SPECS.md` §41 records the Wallust template decision.
- **ROADMAP scope item "theme and visual profile infrastructure":** passed with a limitation.
  - All tokens are built in one pure function (`buildTokens`) from base values plus override layers (today the accessibility options). A visual profile becomes one more layer.
  - The Minimal, Glass, Balanced and Compact profiles themselves belong to ROADMAP Phase 5.
- **Changes to the user's desktop:** only the authorized `[templates]` entry in `~/.config/wallust/wallust.toml` and its template, with a backup (P1-005). Every runtime test ran in the nested Hyprland or headless.
- **Blockers:** none critical.
- **Open items carried forward to Phase 2 planning:**
  - How feature modules attach to `ScreenScope` (first per-monitor module).
  - The module list moves from `shell.qml` to the config service.
  - Every new `components/*` or `services/*` directory used by modules must be imported in `shell.qml` (§21.2).
  - The exact fractional scale needs a Hyprland service if a module requires it.
  - No text-scale setting exists yet.
- **Still open from Phase 0:**
  - The shared session D-Bus in dev runs (before notifications and tray, Phase 3).
  - `checkupdates` is missing (Phase 3).
  - Stopping dunst requires authorization.
- **Not covered:**
  - Performance baselines (Phase 6).
  - Physical monitor hotplug and orientation changes.
  - Visual checks of high contrast.
- **Phase 2 prerequisites:**
  - Config and theme services are ready.
  - `Surface` and `TextLabel` exist.
  - Per-monitor scopes follow hotplug.
  - Isolated module loading works.
  - The nested runtime supports visual checks (`--dev-module`, `--screenshot`) and hotplug tests.

---

# 9. Completed Phase — P2: Shell Foundation

**Objective:** Build the shell's surfaces and interaction infrastructure (`ROADMAP.md` Phase 2):
- the four perimeter bars on every monitor;
- the widget framework;
- the shared panel and popup system;
- keyboard and focus handling.

**Phase status:** COMPLETED (2026-12-01). Released as `v0.2.0`. Phase 3 is planned in §10.

**Planning inputs** (inspected 2026-12-01, read-only):

- **Desktop:** one monitor, `HDMI-A-1`, 3440x1440 at scale 1. Waybar runs from `configs/auto_start.lua` and reserves 39 px at the top. Its layer namespaces are `awww-daemon`, `waybar` and `notifications`.
- **Hyprland config:** Lua. Layer blur is set per namespace with `hl.layer_rule` in `~/.config/hypr/configs/windowrules.lua`.
- **Quickshell 0.3.2 provides:**
  - Windows: `PanelWindow` (`anchors`, `margins`, `exclusiveZone`, `exclusionMode`, `aboveWindows`, `focusable`) and `PopupWindow`/`PopupAnchor`.
  - Input and layering: `Region` (input masks), `WlrLayershell` and `WlrKeyboardFocus`.
  - Hyprland: `HyprlandFocusGrab` (click-outside) and `GlobalShortcut`.
  - `LazyLoader`.
- **Available from Phase 1:**
  - `ConfigService` and `ThemeService`.
  - `Surface` and `TextLabel`.
  - `ScreenScope`, one per monitor.
  - `ModuleLoader`.
  - The nested runtime with `--dev-module`, `--screenshot` and `--hotplug`.
- **Safety:** all Phase 2 work runs in the nested Hyprland. Waybar, the user's Hyprland configuration and binds are not touched. Switching the real session from Waybar to mao-shell is a separate, authorized step that is not part of this phase.

**Out of scope, with where it goes:**
- Workspaces and the active window title need the Hyprland service (Phase 3).
- Desktop Edit Mode, drag-and-drop and layout profiles (`COMPONENT_SPECS.md` §6.3–6.4) are Phase 4.
- Subpanels (§7.5) come with the dashboards in Phase 4.
- Reactive cursor behaviour (§5.4) is Phase 5.
- The production switch from Waybar comes when the user decides.

**Pending decisions:**
- **Icon source:** custom icon style, `COMPONENT_SPECS.md` §8.7. It is decided before the first widget that needs icons. Phase 2 widgets use text.
- **Bar thickness:** initial values are theme tokens (top 38 px, the other bars 30 px). They are tuned with the user on screenshots.

**Task order:** P2-001 → P2-002 → (P2-003, P2-004, P2-006) → P2-005 → P2-007 → P2-008 → P2-009.

## P2-001 — Module Registry and Per-Monitor Module Hosting

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P1-002, P1-003, P1-007

**Description:**

Move the module list out of `shell.qml` and let modules run once per monitor, inside that monitor's `ScreenScope` (`DESIGN_PATTERNS.md` §7, §11).

**Acceptance criteria:**

- [x] A module registry in `core/` maps each module name to its file and its kind (`global` or `screen`).
- [x] The configuration only disables registered names (`modules.disabled`, a list of names; every registered module is enabled by default). A file path from the configuration is never loaded.
- [x] A `screen` module gets one isolated instance per monitor, with its `ScreenScope` injected. A failure on one monitor does not affect the others.
- [x] Enabling or disabling a module in the configuration loads or unloads it live.
- [x] Hotplug creates and destroys per-monitor instances without warnings.
- [x] The development module (`--dev-module`) keeps working.
- [x] `DESIGN_PATTERNS.md` §7 documents the module contract.

**Validation:**

- Unit tests for registry and configuration validation.
- Integration test: toggle a module through `qs ipc call config set`.
- `run-nested.sh --check --hotplug` with a test `screen` module.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `core/moduleRegistry.js` (registry, validation, development entry, `modules.disabled`).
  - `ModuleLoader.active`, with instances created and destroyed live.
  - `ScreenScope` and `ScreenScopes` host `screen` modules.
  - `shell.qml` waits for the configuration and provides the `modules` IPC target.
  - `config/defaults.json` gained `modules.disabled: []`. `tests/modules/ProbeModule.qml` is the test module.
- **Unit tests:** `tests/core/tst_moduleRegistry.qml` covers:
  - entry and path validation (absolute paths, `..`, non-`.qml` files);
  - duplicates and the development entry;
  - `modules.disabled` parsing.
  - All unit tests: 64 passed.
- **Integration test:** `tests/integration/module-hosting.sh` passed. It runs headless and checks:
  - a module disabled in the file before startup never starts;
  - live enable and disable start and stop it exactly once;
  - a `screen` module gets one `dev@<screen>` instance per screen, with `screenScope` injected, and toggles live on every screen;
  - unknown and non-string names are logged while the module keeps running;
  - `modules.path` is rejected;
  - an invalid development path is ignored and nothing is loaded.
- **Hotplug:** `run-nested.sh --check 3 --hotplug --dev-module tests/modules/ProbeModule.qml --dev-module-kind screen` passed. The `dev@` instances matched the screens after every add and remove in three cycles (`["dev@WAYLAND-1"]` ↔ `["dev@MAO-TEST-1","dev@WAYLAND-1"]`).
- **Regression:** `run-nested.sh --check 3 --dev-module tests/visual/ComponentPreview.qml` passed.
- **Full run:** `scripts/check.sh --runtime 5` passed:
  - qmllint, `bash -n` and unit tests;
  - three integration tests;
  - the runtime check with hotplug.
  - ShellCheck failed on the first full run with an SC2119 note caused by the new optional `start_shell` arguments. After the fix, `scripts/check.sh --runtime 5` gave 13 passed, 0 failed.
- **Findings:**
  - `qs ipc` mangles arguments that start with `[`. JSON arrays are passed with a leading space (`VALIDATION_STRATEGY.md` §3).
  - Delegates that use outer ids need `pragma ComponentBehavior: Bound` for qmllint.
- **Not covered:** a runtime failure limited to one monitor's instance was not provoked. Isolation comes from one loader per instance; compile failures are covered by P1-002.


## P2-002 — Perimeter Bar Surfaces

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-001, P1-006

**Description:**

Create the `bar` screen module: four layer-shell bars (top, bottom, left, right) on every monitor. Together they form one continuous frame with rounded inner corners (`COMPONENT_SPECS.md` §5.1, §5.3, §5.5).

**Acceptance criteria:**

- [x] Each monitor reserves each bar's space with a layer surface named `mao-shell-bar-<edge>`, with an exclusive zone equal to its thickness. One frame surface (`mao-shell-frame`) draws the four bars.
- [x] Thickness comes from new theme tokens (`barThickness`, `barThicknessTop`), not from the module.
- [x] The input region matches the drawn frame (input `Region`), so the desktop area inside it, including next to the rounded corners, stays clickable.
- [x] Each bar has start, center and end sections, laid out horizontally or vertically according to its edge.
- [x] Bars follow hotplug, geometry and scale changes.
- [x] `run-nested.sh` adds a layer blur rule for `mao-shell-frame` in the nested config only.

**Validation:**

- Nested run:
  - `hyprctl -i <nested> monitors -j` shows the reserved areas;
  - the screenshot is reviewed;
  - `--hotplug` passes with the bars loaded.
- Manual check that clicks inside the frame corners reach the window below.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `modules/bar/`: `Bar.qml`, `BarFrame.qml`, `BarExclusion.qml` and `BarEdge.qml`, registered as the `screen` module `bar`.
  - Tokens `barThickness` (30) and `barThicknessTop` (38) in `themeLogic.js` and `ThemeService`.
  - Design in `DESIGN_PATTERNS.md` §11.
- **Reserved space:**
  - In the nested Hyprland, `hyprctl monitors` showed `reserved: [30,38,30,30]` (left, top, right, bottom).
  - `hyprctl layers` listed `mao-shell-frame` at full screen and the four `mao-shell-bar-*` surfaces on their edges.
  - A kitty window was tiled inside the frame.
- **Visual:** screenshot `~/.local/share/mao-shell/evidence/p2-002-frame.png`, reviewed.
  - One continuous frame with rounded inner corners and no seams.
  - Translucent: Hyprland's background text shows through the bottom bar.
  - The I-beam cursor over kitty shows that pointer input reached the window through the full-screen frame surface.
- **Hotplug:** `scripts/check.sh --runtime 5` gave 13 passed, 0 failed. The runtime check with three hotplug cycles ran with the bar loaded on every output, without warnings.
- **Headless:** the bar fails without a `PanelWindow` backend. `module-hosting.sh` checks that the failure is isolated (the `dev` module stays active).
- **Findings:**
  - Modules are now loaded from `file://` URLs. Under `qs:` a module's sibling files were "not a type".
  - The linter wrongly reports `PanelWindow` as uncreatable, so a scoped `uncreatable-type` suppression is added.
- **Manual check (user, 2026-12-01):** two kitty windows side by side in an interactive nested session. All of these behave as expected:
  - clicking and typing in both, including next to the rounded inner corners;
  - focus following the pointer between them;
  - clicks on the bars not reaching the windows.
- **Thickness:** the user accepted 38/30 px for now. It is changed through the two theme tokens.
- **Runner fix:**
  - The first interactive session started with only Hyprland's invisible `FALLBACK` monitor; the window output registered late. Windows went to the invisible output, and the user saw rendering glitches.
  - `run-nested.sh` now waits for a real (non-`FALLBACK`) output before starting the shell, and fails otherwise. The glitch did not reappear.
  - A second kitty restored itself maximized (kitty remembers its window state). Test windows are opened with `kitty -o remember_window_size=no`.


## P2-003 — Bar Visibility Modes

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-002

**Description:**

Give each bar an independent visibility mode: always visible, auto-hide or hidden (`COMPONENT_SPECS.md` §5.2).

**Acceptance criteria:**

- [x] `bars.<edge>.visibility` is validated, defaults to `always` and applies live.
- [x] Auto-hide:
  - reserves no space;
  - shows a subtle indicator line;
  - reveals the bar when the pointer reaches the edge;
  - hides it again after a delay.
- [x] Hidden bars reserve no space and take no input.
- [x] Reduced motion makes the transitions instant.

**Validation:**

- Unit tests for the configuration values.
- Nested run: switch modes through IPC and check the reserved areas with `hyprctl`.
- Screenshot review.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `modules/bar/barLogic.js` (modes, shown and reserved thickness, corner radius).
  - `BarEdgeState.qml` (reveal by `HoverHandler`, 700 ms hide delay, animated thickness).
  - `BarFrame.qml` follows each bar's shown thickness.
  - `BarExclusion` reserves only for `always`.
  - New token `barIndicatorThickness` (3).
  - Defaults `bars.<edge>.visibility: "always"`.
- **Unit tests:** `tests/modules/bar/tst_barLogic.qml` covers mode validation, shown and reserved thickness, and corner radius scaling. All unit tests: 89 passed.
- **Nested run** (`--temp-config`):
  - `hyprctl monitors` showed `reserved` change from `[30,38,30,30]` to `[0,0,30,30]` after setting top to `autohide` and left to `hidden`.
  - `bogus` on the right bar fell back to `always` with one warning.
  - Screenshots `p2-003-top.png`, `p2-003-retracted-small.png` and `p2-003-corners.png` were reviewed:
    - the top bar retracted to a thin line;
    - moving the pointer to the top edge revealed it, clock included;
    - it retracted after the pointer left;
    - the left bar was gone, with no corners on that side.
  - With `accessibility.reducedMotion` the bar was fully shown 30 ms after the pointer reached the edge.
- **Fix during validation:** a retracted bar left a full 16 px corner under its 3 px line. The radius now scales with the shown thickness.
- `scripts/check.sh --runtime 5`: 13 passed, 0 failed.
- **Not covered:** the pointer reveal was driven by Hyprland cursor warps, not a physical mouse. A quick manual check is welcome.


## P2-004 — Widget Framework and Default Distribution

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-002

**Description:**

Let widgets be assigned to any bar and section, with ordering, per-widget settings and automatic persistence (`COMPONENT_SPECS.md` §6.1–6.2). Edit Mode and drag-and-drop are Phase 4.

**Acceptance criteria:**

- [x] A widget registry maps each widget type to its component, the orientations it supports and its default settings.
- [x] The distribution lives in the configuration as `bars.<edge>.widgets`, a list of `{ type, id, section, enabled, settings }`. It is validated; unknown types and invalid entries are skipped with a warning.
- [x] The distribution structure is in `config/defaults.json` (`bars.<edge>.widgets`, empty). Its default content arrives with the first real widget (P2-005).
- [x] Each widget is loaded in isolation: a failing widget is logged and the bar keeps working.
- [x] Changing the distribution (order, move between bars, enable, settings) through the config service applies live on every monitor and is persisted.

**Validation:**

- Unit tests for distribution validation.
- Integration test through `qs ipc call config set`.
- Nested run with a deliberately broken test widget.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `modules/bar/widgetLogic.js` (registry, distribution validation, settings merge).
  - `WidgetHost.qml` (isolated loading).
  - `BarEdge.qml` sections fed by the configuration through `Bar.qml` and `BarFrame.qml`.
  - `config/defaults.json` gained `bars.<edge>.widgets: []`.
  - Test widgets: `tests/widgets/LabelWidget.qml` and `BrokenWidget.qml`.
  - `run-nested.sh --temp-config`.
  - The contract is in `DESIGN_PATTERNS.md` §11.
- **Unit tests:** `tests/modules/bar/tst_widgetLogic.qml` (12 tests) covers:
  - registry validation;
  - order and defaults;
  - disabled widgets;
  - invalid entries (8 kinds);
  - settings fallback;
  - copy safety;
  - sections.
  - All unit tests: 76 passed.
- **Nested run** with `MAO_SHELL_DEV_WIDGET=tests/widgets/LabelWidget.qml` and `--temp-config`:
  - The distribution was set through `qs ipc call config set bars.*.widgets`. Screenshot `~/.local/share/mao-shell/evidence/p2-004-widgets.png`, reviewed:
    - top: start, center and end;
    - left: center, vertical;
    - right: start and end, vertical;
    - bottom: center.
    - The unknown type `nope` was skipped with a warning.
  - Adding the virtual output `MAO-TEST-1` gave it all 7 widgets.
  - Moving `t1` from the top bar to the end of the left bar applied live on both monitors and was persisted to the temporary `config.json`.
  - The untouched bottom widget was not rebuilt (one activation in the log).
  - `~/.config/mao-shell/config.json` was not created.
- **Isolation:** with `BrokenWidget.qml`:
  - its compile error was logged (`widget "broken" (dev) ... failed`);
  - `bar@WAYLAND-1` stayed `active` and the shell kept running;
  - an unrelated configuration change did not repeat the warnings.
- **Fix during validation:** distribution warnings were repeated on every configuration change. They are now logged only when the set of errors changes.
- `scripts/check.sh --runtime 5`: 13 passed, 0 failed.


## P2-005 — Clock Widget

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-004

**Description:**

The first real widget. It needs no system service, so it proves widget settings and both bar orientations.

**Acceptance criteria:**

- [x] The clock uses Quickshell's `SystemClock`, with no polling timer of its own.
- [x] It renders horizontally and vertically with `TextLabel`, using tabular numerals.
- [x] A validated `format` setting (24-hour by default) applies live.
- [x] The default distribution in `config/defaults.json` places the clock (moved here from P2-004, which delivered the structure).

**Validation:**

- Unit tests for format validation.
- Nested screenshots on a horizontal and a vertical bar.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `modules/bar/widgets/Clock.qml`: `SystemClock`, whose precision is minutes, or seconds when the format shows them.
  - `modules/bar/widgets/clockLogic.js`: format validation, the seconds check and vertical text.
  - The `clock` widget type is registered (both orientations, default `format: "HH:mm"`).
  - The default distribution puts the clock at the end of the top bar (`COMPONENT_SPECS.md` §9.1).
- **Unit tests:** `tests/modules/bar/tst_clockLogic.qml` covers:
  - valid formats;
  - rejected formats: non-string, empty, rich text, date-only and too long;
  - seconds detection and vertical splitting.
  - All unit tests: 83 passed.
- **Nested run** with `--temp-config`. The screenshots `p2-005-default.png`, `p2-005-vertical.png` and `p2-005-crops.png` were reviewed:
  - the default config shows `13:17` at the end of the top bar;
  - a live change added a vertical `HH:mm:ss` clock to the left bar, shown as `13/17/25`;
  - two captures two seconds apart differed, so the seconds tick;
  - a `<b>x</b>` format fell back to `HH:mm` with one warning, and an unrelated configuration change did not repeat it.
- **Fix during validation:** the format warning was logged twice at creation. It is now logged once per rejected format.
- `scripts/check.sh --runtime 5`: 13 passed, 0 failed.


## P2-006 — Interactive Primitives and Focus Indicator

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P1-006

**Description:**

Add the smallest set of interactive components that bars and panels need (`DESIGN_PATTERNS.md` §2, §12, `qml-component` skill).

**Acceptance criteria:**

- [x] A button with idle, hover, pressed, focused and disabled states. States are not shown by colour alone.
- [x] Keyboard activation (Enter/Space) and pointer activation emit the same signal.
- [x] One visible focus indicator, reused by every interactive component.
- [x] Only theme tokens are used, and the files are documented in `DESIGN_PATTERNS.md` §2.

**Validation:**

- qmllint and unit tests where there is logic.
- Nested preview screenshot of every state.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `components/buttons/ActionButton.qml` with `buttonLogic.js`.
  - `components/controls/FocusRing.qml`.
  - Token `focusRingWidth` (2).
  - Both directories imported in `shell.qml` (`DESIGN_PATTERNS.md` §21.2).
  - Documented in `DESIGN_PATTERNS.md` §2.
  - Preview buttons added to `tests/visual/ComponentPreview.qml`.
- **Unit tests:** `tests/components/buttons/tst_buttonLogic.qml` covers state priority, activation keys and when activation is allowed. All unit tests: 94 passed.
- **Nested preview** (`--dev-module tests/visual/ComponentPreview.qml`). Screenshots `p2-006-buttons.png`, `p2-006-states.png` and `p2-006-tab-full.png` were reviewed:
  - every state is visible: focus ring, normal, emphasized, disabled (dimmed) and busy ("…");
  - hover adds the outline and the pointing-hand cursor;
  - Space and Return on the focused button each added exactly one click (keys sent with `hl.dsp.send_shortcut` to the nested window only);
  - Tab moved the ring to the next button and skipped the disabled one.
- **Fix during validation:** the emphasized label used `primary`, which the theme guarantees only at 3:1 (indicators), not 4.5:1 (text). The label now keeps the text colour and is bold.
- `scripts/check.sh --runtime 5`: 13 passed, 0 failed.
- **Not covered:**
  - The pressed state (1 px label shift) was not captured; it comes from `visualState`, which is unit tested.
  - The first keyboard sample (0 → 3 clicks) was not attributable, because several dispatcher syntaxes were tried before it. The later samples were exactly +1 per key.


## P2-007 — Panel and Popup Infrastructure

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-002, P2-006

**Description:**

A shared panel system: panels extend inward from a bar and look connected to it (`COMPONENT_SPECS.md` §7.1, §7.2, §7.4).

**Acceptance criteria:**

- [x] Before implementation, decide where panel state lives (which panel is open, on which monitor) and record that location in `DESIGN_PATTERNS.md` §20.
- [x] A panel opens anchored to its bar or widget, with an open and close animation (instant with reduced motion).
- [x] Escape and a click outside (`HyprlandFocusGrab`) close the active panel.
- [x] Contextual hover panels:
  - only show information;
  - stay open while the pointer moves from the trigger into the panel;
  - close after a tolerance delay once the pointer has left both.
- [x] Demonstrated with an informational date panel on the clock.

**Validation:**

- Nested runs: open and close by pointer and by IPC.
- Escape and click-outside checked manually.
- Screenshots reviewed.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `services/panels/PanelService.qml` with `panelLogic.js` (state, IPC).
  - `modules/bar/PanelHost.qml`.
  - Panel drawing, input region, keyboard focus and focus grab in `BarFrame.qml`.
  - Trigger handling in `WidgetHost.qml`.
  - The clock's date panel.
  - `services/panels/` recorded in `DESIGN_PATTERNS.md` §20.
- **Unit tests:** `tests/services/panels/tst_panelLogic.qml` (state transitions, hover vs pinned, toggle) and `place()` in `tst_barLogic.qml`. All unit tests: 103 passed.
- **Integration test:** `tests/integration/panels.sh` (headless IPC) passed: open, toggle, replace, close, invalid names.
- **Nested run:**
  - `qs ipc call panels open clock` drew the date panel as a tab under the clock (`p2-007-pinned-crop.png`, reviewed) and it stayed open.
  - A synthetic Escape (`hl.dsp.send_shortcut`) closed it.
- **Fixes during validation:**
  - The focus grab was cleared 5 ms after opening, so the panel closed at once. It now starts 50 ms later.
  - An odd-even path with the panel rectangle drew a diagonal artifact; the panel now has its own path.
  - The edge-state strips are disabled unless the bar is `autohide`.
- **Manual check (user, 2026-12-01)** in an interactive nested session:
  - hover opens the clock panel, which stays while the pointer moves into it and closes after leaving both;
  - a click pins it and a second click closes it;
  - a click outside closes it;
  - Escape on the real keyboard closes it.
  - Cursor warps could not drive hover, because the host pointer was inside the nested window.
- **Fix from the manual check:** after the nested window was resized, the panel opened near the middle of the bar instead of under the clock.
  - The last host is kept between openings, and its anchor point did not follow monitor size changes; it now also follows the frame size and each opening.
  - Verified on a headless output: open at 1920x1080, change to 1280x720, reopen. The panel sits under the clock both times (`p2-007-resize.png`).
- `scripts/check.sh --runtime 5`: 14 passed, 0 failed.
- **Not covered:** hover on an `autohide` bar was not checked.


## P2-008 — Keyboard Access and Global Shortcuts

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-007

**Description:**

Make panels reachable and usable from the keyboard (`COMPONENT_SPECS.md` §3.5, §8.8).

**Acceptance criteria:**

- [x] IPC actions open, close and toggle panels.
- [x] Shortcuts are registered with `GlobalShortcut`. They are bound only in the nested Hyprland config for testing.
- [x] Tab order inside a panel is logical, focus is always visible, and closing restores the previous focus.
- [x] The binds needed in the user's Hyprland config are documented as a proposal, not applied.

**Validation:**

- Nested run: trigger the shortcuts through the nested binds and check the panel state through IPC.
- Manual keyboard walk-through.

**Evidence:** Run on 2026-12-01 (Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Code:**
  - `services/hyprland/HyprlandService.qml` (focused monitor, global shortcuts) with `shortcutLogic.js`.
  - Panel IPC actions from P2-007 (`qs ipc call panels open|close|toggle`).
  - Test widget `tests/widgets/PanelButtonsWidget.qml`.
  - Test binds in the nested config only.
  - Proposal `docs/HYPRLAND_INTEGRATION.md`.
- **Unit tests:** `tests/services/hyprland/tst_shortcutLogic.qml` covers built-in entries, validation and qualified names. All unit tests: 108 passed.
- **Nested run** (`--temp-config`, keys and shortcuts sent to the nested instance only):
  - `hl.dsp.global("mao-shell:panel-clock")` pinned the clock panel on the focused monitor (`WAYLAND-1`), and a second press closed it.
  - With the panel open, `mao-shell:panel-close` closed it.
  - The frame held keyboard focus while the panel was open, and focus returned to kitty after closing.
  - In the test widget's pinned panel, Tab moved the focus ring first → second → third and wrapped to first (`p2-008-tabs.png`, reviewed).
  - Escape closed the panel and focus returned to kitty.
- **Conflict found:** `SUPER + C` already closes windows in the user's `keybindings.lua`. The proposal uses `SUPER + ALT + C` instead.
- `scripts/check.sh`: 14 passed, 0 failed.
- **Not covered:** the binds were triggered through `hyprctl dispatch hl.dsp.global(...)`, not by pressing the nested keys physically.


## P2-009 — Phase 2 Review and Completion

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-001 to P2-008

**Description:**

Verify the ROADMAP Phase 2 completion criteria and record the phase as complete.

**Acceptance criteria:**

- [x] All P2 tasks are completed with evidence.
- [x] ROADMAP Phase 2 completion criteria are verified one by one.
- [x] `check.sh --runtime` passes on a clean tree.
- [x] Phase 3 prerequisites are confirmed.

**Validation:**

- Clean validation run and review of all P2 evidence.

**Evidence:** Phase 2 completion report (2026-12-01; Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Tasks:** P2-001 to P2-008 are `COMPLETED`, each with recorded evidence. P2-002 and P2-007 include the user's manual checks.
- **Clean validation run:** the working tree was clean at `0c2b298`. `scripts/check.sh --runtime 10` gave 15 passed, 0 failed:
  - qmllint (36 QML, 10 JS), `bash -n` ×7, ShellCheck;
  - 108 unit tests in 11 files;
  - 4 integration tests;
  - the runtime check with three hotplug cycles and the bar loaded.
- **Static audit:**
  - no colour literals outside `FALLBACK_PALETTE`;
  - the only external process is the theme service's `mkdir -p` (argument array);
  - IPC targets: `config`, `theme`, `screens`, `modules` and `panels`. Only `config` writes, and every input is validated.
- **ROADMAP Phase 2 completion criteria:**
  - *Main shell surfaces render correctly:* the four-bar frame, bar widgets and panels were reviewed on screenshots (P2-002 to P2-007), including after a resolution change.
  - *Surface lifecycle and visibility behave predictably:*
    - bar visibility modes with reserved space checked through `hyprctl` (P2-003);
    - panels open and close by hover, click, Escape, a click outside and IPC (P2-007);
    - modules are enabled and disabled live (P2-001).
  - *Multiple monitors are supported:* one bar per monitor follows hotplug, widgets appear on a newly added output, and panels open on the right monitor (P2-001, P2-002, P2-004, P2-007).
  - *Keyboard interaction and focus behavior are functional:*
    - button activation and Tab focus (P2-006);
    - Tab inside panels, Escape, focus returned on close, and global shortcuts on the focused monitor (P2-008).
  - *Normal desktop windows remain managed by Hyprland:* windows tile inside the reserved frame, and only `always` bars reserve space.
  - *Shell surfaces do not interfere with ordinary window management:*
    - the frame's input region passes clicks to windows (user check);
    - the frame takes keyboard focus only while a pinned panel is open, and returns it.
- **Scope notes:**
  - "Popup and overlay systems": bar panels are delivered.
  - Full-screen overlays (scrim, launcher-style) are not needed by any Phase 2 feature. They come with their first user, the launcher and dashboards (Phase 4).
  - Subpanels are Phase 4, as planned.
- **Resource observation** (not a baseline; budgets are set in Phase 6). Idle shell in the nested Hyprland, one 1910x1031 output, clock widget:
  - 0 CPU ticks over 20 s;
  - RSS 394 MB;
  - 12 threads.
  - The RSS is worth profiling in Phase 6. It includes the Qt Quick and GPU driver stacks.
- **Blockers:** none critical.
- **Carried forward:**
  - The binds and layer rule proposed in `docs/HYPRLAND_INTEGRATION.md` are applied at the production switch, with authorization.
  - Not checked: hover on an `autohide` bar with a panel, physical monitor hotplug and orientation, visual checks of high contrast.
  - Cursor warps cannot drive hover while the host pointer is inside the nested window; pointer behaviour needs manual checks.
  - No text-scale setting yet.
  - From earlier phases: the shared session D-Bus in dev runs (before notifications, Phase 3), `checkupdates` is missing, and stopping dunst requires authorization.
- **Phase 3 prerequisites:**
  - Services follow one convention: status, IPC and logic in `.js`.
  - `HyprlandService` exists as the Hyprland integration point.
  - Bar widgets, panels and the button can show system state.
  - Module and widget failures are isolated.


---

# 10. Completed Phase — P3: System Integrations

**Objective:** Reliable, independently managed services that expose real system state to the UI (`ROADMAP.md` Phase 3).

**Phase status:** COMPLETED (2026-12-02). Released as `v0.3.0`. Phase 4 is planned in §11.

**Planning inputs** (inspected 2026-12-01, read-only):

- **Quickshell 0.3.2 modules:**
  - `Services.Pipewire`, `Services.Mpris`, `Services.Notifications`, `Services.SystemTray` and `Services.UPower`;
  - `Networking` and `Bluetooth`;
  - `Hyprland` (workspaces, monitors, toplevels).
- **Running services:**
  - PipeWire, WirePlumber and pipewire-pulse (user);
  - NetworkManager and BlueZ (system). `iwd` and `systemd-networkd` are inactive.
- **Session bus:**
  - `org.freedesktop.Notifications` currently has no owner; dunst is D-Bus activatable.
  - The tray watcher `org.kde.StatusNotifierWatcher` is owned by `kded6`.
  - MPRIS players: Spotify and `playerctld`.
- **Hardware:**
  - Intel i7-8700 (`coretemp`), 32 GB RAM, NVIDIA RTX 3060 Ti (`nvidia-smi` works).
  - hwmon devices: `acpitz`, `nvme`, `gigabyte_wmi` and `coretemp`.
  - No battery. UPower is present, but there is nothing to show on this desktop.
- **Tools present:** `wpctl`, `nmcli`, `bluetoothctl`, `playerctl`, `sensors`, `yay`, `cliphist` and `flameshot`.
- **Tools missing:** `checkupdates` (`pacman-contrib`) and `iwctl`.

**Principles for this phase:**
- Services first. Each service follows `DESIGN_PATTERNS.md` §7: status, IPC and logic in `.js`.
- Bar indicators and dashboards for these services are Phase 4 (`ROADMAP.md`). The exception is the workspaces and window-title widgets, which Phase 2 deferred to the Hyprland service.
- No change to the user's system without authorization.

**Out of scope:**
- The system tray: its watcher is owned by `kded6`, and the tray belongs with the right bar's Phase 4 work.
- Battery and power UI (no battery here).

**Pending decisions:**
- ~~Whether to install `pacman-contrib` (P3-010).~~ Resolved 2026-12-01: the user installed it (1.13.1).
- The production switch: taking the notification name and replacing Waybar. dunst and Plasma notifications are D-Bus activated on demand, so the switch has to handle their activation files (P3-009).

**Task order:** P3-001 and P3-002 → (P3-003, P3-004, P3-005, P3-006, P3-007, P3-008, P3-012 in any order) → P3-009 → P3-010 → P3-011.

## P3-001 — Isolated Session Bus for Development Runs

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-009

**Description:**

Let `run-nested.sh` give the shell a private session D-Bus. Services that claim a bus name (the notification server) can then be tested without touching the user's desktop. This closes the limitation carried since Phase 0.

**Acceptance criteria:**

- [x] `run-nested.sh --private-bus` starts the shell under its own session bus (`dbus-run-session`). It is documented, including what that hides: MPRIS players and the tray of the real session.
- [x] With the option, a name claimed by the shell is not visible on the user's session bus (checked with `busctl --user`).
- [x] Without the option, behaviour is unchanged.

**Validation:**

- Nested run with and without the option, comparing the bus names on both buses.

**Evidence:**

- `scripts/run-nested.sh --check 5 --private-bus --dev-module tests/modules/BusNameProbe.qml`: PASS (2026-12-01). The shell ran under `dbus-run-session` with a minimal config (no service directories). Names of the shell on the private bus: `:1.0` and `org.freedesktop.Notifications` (claimed by the probe's `NotificationServer`). On the user's bus: none (`busctl --user list`, by PID).
- `scripts/run-nested.sh --check 8 --dev-module tests/modules/BusNameProbe.qml` (no option): PASS. The shell had its usual connection on the user's bus, and the probe logged "not on a private bus: no bus name claimed"; `org.freedesktop.Notifications` on the user's bus stayed activatable, unowned.
- The only new log line under the private bus is the missing desktop portal warning, added as known noise for `--private-bus` only (`docs/validation/VALIDATION_STRATEGY.md` §6).
- `scripts/check.sh`: 14 passed, 0 failed.


## P3-002 — Shared Process and Polling Conventions

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-009

**Description:**

A reusable way to run external commands safely, used by the metrics and update services (`DESIGN_PATTERNS.md` §9, AGENTS §13).

**Acceptance criteria:**

- [x] A small QML helper wraps `Process`:
- [x]   - argument arrays only, with a timeout and an explicit exit-status check;
- [x]   - no overlapping runs;
- [x]   - stderr is captured and only a bounded excerpt is logged.
- [x] Pure parsing and command validation live in `.js` files with unit tests.
- [x] A missing executable is reported as `unavailable`, not as an error loop.
- [x] `DESIGN_PATTERNS.md` §9 documents the helper, the polling intervals and the backoff rules.

**Validation:**

- Unit tests for the parsing and validation.
- Headless integration test: timeout, non-zero exit, missing binary and overlap protection.

**Evidence:**

- `core/CommandRunner.qml` and `core/commandLogic.js`, documented in `DESIGN_PATTERNS.md` §9 (command runner, polling and backoff).
- Before writing it, the installed `Process` was checked headless. A binary it cannot start only logs `WARN Process failed to start` and emits no signal. Stopping sends SIGTERM (exit 15, crash status). Setting `running` again during a run is ignored. So the runner looks the program up first with an argument-safe `command -v`.
- `tests/core/tst_commandLogic.qml`: 9 passed (validation, including shell metacharacters as plain data; outcome; excerpt; bounded output; backoff; interval clamping).
- `tests/integration/command-runner.sh` (headless, probe `tests/modules/CommandProbe.qml`): all checks passed. It covers success with stdout, exit 3 with the stderr excerpt warned once across two failures, a timeout, SIGKILL after an ignored SIGTERM (exit 9), an overlapping run rejected, cancel, and a missing binary. The missing binary was `unavailable` and never run, logged once, with no Quickshell start warning. An invalid command was rejected.
- `scripts/check.sh --runtime`: 17 passed, 0 failed (2026-12-01).


## P3-003 — Hyprland Workspaces and Active Window

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-008

**Description:**

Extend `HyprlandService` with workspaces and the active window per monitor, and add the two top-bar widgets that Phase 2 deferred (`COMPONENT_SPECS.md` §9.4, §9.5).

**Acceptance criteria:**

- [x] The service exposes workspaces (id, name, monitor, active, occupied, special) and the active window title for each monitor, event-driven through `Quickshell.Hyprland`.
- [x] A workspace switch is requested through the service; the UI never dispatches directly.
- [x] Workspaces widget:
- [x]   - rounded segments showing active, occupied and empty states, not by colour alone;
- [x]   - click to switch;
- [x]   - dynamic and special workspaces;
- [x]   - only the workspaces of its own monitor.
- [x] Active window title widget: elided, and hidden when there is no room or no window.
- [x] The default distribution puts both in the top bar's center section.

**Validation:**

- Unit tests for the workspace model logic.
- Nested run: create, switch and empty workspaces on two outputs, then review screenshots.

**Evidence:**

- `HyprlandService`: `workspacesFor`, `focusWorkspace`, `windowTitle` and the IPC target `hyprland`; logic in `services/hyprland/workspaceLogic.js`. Widgets `modules/bar/widgets/Workspaces.qml` and `ActiveWindow.qml`. `WidgetHost` and `BarEdge` now give widgets the `room` along the bar (`DESIGN_PATTERNS.md` §11).
- `tests/services/hyprland/tst_workspaceLogic.qml`: 11 passed. It covers empty slots, other monitors, special workspaces, named and out-of-range ids, `activespecial` parsing, dispatch strings in Lua and legacy syntax, and the rejection of unsafe targets (for example `special:x"); os.exit(`).
- Nested run over IPC (2026-12-01):
  - Opening a window marked workspace 1 occupied, and `focus 3` made workspace 3 active.
  - Toggling `special:magic` added and removed its segment.
  - The window title followed focus per monitor and was "" on an empty workspace.
  - Invalid targets (`focus 0`, an injection in a special name) were rejected with a warning and nothing was dispatched.
- Two outputs (nested window and headless `MAO-TEST-2`): each bar showed only its own monitor's workspaces. For example `1o 2_ 3*o 4_ 5_` on one and `2_ 4_ 5_ 6_ 7*o` on the other, where workspaces 1 and 3 exist on the first monitor and are not offered on the second.
- Screenshots in `~/.local/share/mao-shell/evidence/` (`p3-003-*.png`):
  - active, occupied, empty and special segments;
  - a long title elided in the middle at `maxWidth`;
  - the title hidden with `minWidth` above the room;
  - on an 800 px output with a long clock, the title shrunk to the room without overlapping the clock.
- `scripts/check.sh --runtime`: 17 passed, 0 failed.
- Manual check by the user in the nested session (2026-12-01): clicking numbered and empty segments switches workspace with the animation, and clicking `magic` hides and shows the special workspace. SUPER+S cannot be tested nested: the user's own Hyprland takes it and hid the nested window, which left only the `FALLBACK` output, with the service model still correct.


## P3-004 — System Metrics Service

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-002

**Description:**

CPU, memory, GPU and temperature readings for the bar and the performance dashboard (`COMPONENT_SPECS.md` §10), in `services/system/`.

**Acceptance criteria:**

- [x] CPU and memory come from `/proc` at a configurable interval, default 2 s. There is no polling while nothing consumes the values.
- [x] GPU readings use `nvidia-smi` when it is present. The interval is longer, and the reading is reported `unavailable` otherwise.
- [x] Temperatures come from hwmon sysfs (`coretemp` package temperature, NVMe and others), detected dynamically.
- [x] Parsing is pure and unit tested; the service shows status per metric.

**Validation:**

- Unit tests with captured `/proc` and `nvidia-smi` samples.
- Runtime: values compared with `top` and `nvidia-smi`, and idle CPU of the shell measured.

**Evidence:**

- `services/system/SystemMetricsService.qml` and `metricsLogic.js`; configuration `metrics.intervalMs` (2000) and `metrics.slowIntervalMs` (5000); documented in `DESIGN_PATTERNS.md` §9 and §11.
- `tests/services/system/tst_metricsLogic.qml`: 8 passed, with `/proc/stat`, `/proc/meminfo`, `nvidia-smi` and hwmon samples captured on this machine, plus AMD, multi-drive, `[N/A]` and malformed cases.
- `tests/integration/system-metrics.sh` (headless): all checks passed.
  - With no consumers, nothing is read or run.
  - Once acquired, CPU, memory, GPU and temperatures are ready, with the 1 s interval applied (4 ticks in about 3 s).
  - After release, polling and `nvidia-smi` stop.
  - With a `PATH` without `nvidia-smi`, only the GPU is `unavailable`. That is logged once and never retried, and the CPU stays ready.
- Runtime comparison (2026-12-01):
  - CPU: 16.1 and 16.7 % against `top` at 16 and 17 %.
  - Memory: 25.7 % against `free` at 25.8 % (`MemTotal − MemAvailable`).
  - GPU memory: 1703 MiB, the same as `nvidia-smi`. GPU utilization fluctuates (37–40 % against 26 % in a later sample).
  - Temperatures: CPU package 37 °C against a direct sysfs read of 38 °C; NVMe Composite 33.9 °C; GPU 54.28 °C, the same as `nvidia-smi`. Repeated reads follow the sensor every 5 s.
  - Sensors detected: coretemp "Package id 0" (hwmon3) and NVMe Composite (hwmon1). The gigabyte_wmi board sensors and acpitz are not shown.
- Cost:
  - The shell's own CPU was 0 ticks in 20 s without consumers and 1 tick in 20 s after release.
  - While polling at 2 s / 5 s: 14 ticks in 30 s (CLK_TCK 100), about 0.5 % of one core.
  - Each `nvidia-smi` run takes about 30 ms wall time and 25 ms CPU, every 5 s.
- `qmllint` exited with status 255 and no message on an `as FileView` cast inside a loop. The sensor files reload through a signal instead.
- `scripts/check.sh`: 18 passed, 0 failed.


## P3-005 — Audio Service (PipeWire)

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P2-009

**Description:**

Default output and input devices, volume and mute, through Quickshell's native PipeWire integration (`COMPONENT_SPECS.md` §11).

**Acceptance criteria:**

- [x] The default sink and source are exposed with volume, mute and device name, and follow device changes live.
- [x] Requests for volume, mute and default device go through the service; the reported state stays authoritative.
- [x] When PipeWire is missing, the status is `unavailable`.

**Validation:**

- Nested run: change volume and mute with `wpctl` and through IPC, and check that both stay in sync.
- Check behaviour when the default device changes.

**Evidence:**

- `tests/integration/audio-service.sh`: all 66 checks passed (2026-12-01). It runs against a private PipeWire 1.6.11 and WirePlumber 0.5.19 (`tests/integration/lib/pipewire.sh`), with two test sinks and two test sources and no hardware, instead of a nested run on the real audio stack, so volume, mute and default changes never reach the user's devices. The test confirms that the user's WirePlumber state is unchanged.
  - `wpctl` → service: volume and mute of the sink and the source are seen live.
  - IPC → `wpctl`: `25%`, `+10%`, `150%` (capped at 1.00), toggle mute, source mute and volume.
  - Default device: `wpctl set-default` is followed live, with the new device's volume. `setDefault` over IPC changes the PipeWire default for the sink and for the source.
  - Refused: an unknown kind, an invalid volume, an invalid mute value, an unknown device, and a source given as a sink. None of them changed any state.
  - Without PipeWire the status goes from `initializing` to `unavailable` after 5 s, logged once, and requests are refused. When PipeWire stops, the status becomes `unavailable` with no sink. When it is restarted, the service is `ready` again with the default sink.
- Real system, read-only (headless shell, no requests): the default sink "Audio Interno Estéreo analógico" at 0.998 and the source "Razer Seiren Mini Mono" at 0.792 match `wpctl get-volume` (1.00 and 0.79, rounded to 2 decimals). The service lists 2 sinks and 3 sources, as `wpctl status` does.
- `tests/services/audio/tst_audioLogic.qml`: 8 tests.
- `scripts/run-nested.sh --check 8 --temp-config`: PASS. `scripts/check.sh`: 21 passed, 0 failed.
- Not covered: Bluetooth and hotplugged devices, which have no test devices in the private daemon. Device changes are covered by the default-device checks.

## P3-006 — Media Service (MPRIS)

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-009

**Description:**

Media players through Quickshell's MPRIS integration, without per-player code (`COMPONENT_SPECS.md` §13).

**Acceptance criteria:**

- [x] Players are listed with title, artist, art URL, playback state and capabilities.
- [x] The active player is selected by a documented rule (playing first, then the most recent).
- [x] Play, pause, next and previous are requested through the service, honouring each player's capabilities.

**Validation:**

- Runtime with Spotify and `playerctld`: state changes and control requests.

**Evidence:**

- `tests/integration/media-service.sh`: all 54 checks passed (2026-12-01). It runs on a private session D-Bus with fake MPRIS players (`lib/mpris_player.py`), instead of Spotify and `playerctld`, so the user's music is never paused or skipped.
  - Listing: identity, desktop entry, title, artist, album, length, state and capabilities.
  - Active rule: the newest player wins when none plays. A playing player wins over paused ones, and the most recently playing wins among several. A track change on a paused player does not take over.
  - Requests reach the right player, checked through the calls the fake player received: pause, toggle (Quickshell sends `Play` when the state is known), next, previous and play by id.
  - Refused, with no call reaching the player: next without `CanGoNext`, anything without `CanControl`, and an unknown player.
  - Cover URLs: `file:///` and `https://` are kept, and `javascript:` is dropped.
  - A fake `playerctld` is not listed. Players that quit disappear and the active player falls back.
  - The fake players were never on the user's bus, and the fake player refuses to start without the private-bus marker.
- Real system, read-only (headless shell, no requests sent): Spotify is listed as active, with "New World" by Lavaros, paused, an `https://i.scdn.co/...` cover URL and next allowed. This matches `PlaybackStatus` and `Metadata` read with `busctl --user`.
- `tests/services/media/tst_mediaLogic.qml`: 5 tests.
- `scripts/run-nested.sh --check 8 --temp-config`: PASS. `scripts/check.sh`: 24 passed, 0 failed.
- Real Spotify control, with the user's agreement (2026-12-01, headless shell on the session bus): play, pause, two togglePlaying, next and previous all returned `ok`, and after each one the service state matched `PlaybackStatus` from `busctl --user`. Next moved to another track, and previous went back to "New World". Spotify was left paused, as it was before the test.
- Running `playerctld` is covered by the fake `playerctld` name.

## P3-007 — Network Service

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-002

**Description:**

Network state through `Quickshell.Networking`, with NetworkManager as the detected backend (`COMPONENT_SPECS.md` §14).

**Acceptance criteria:**

- [x] Connectivity, the primary connection (type, name, signal) and the Wi-Fi device state are exposed read-only and follow changes live.
- [x] Connect and disconnect actions are deferred to the controls in Phase 4, unless the API makes them trivial and safe.
- [x] Without NetworkManager, the status is `unavailable`.

**Validation:**

- Runtime: compare with `nmcli`, and toggle a connection only with the user's agreement.

**Evidence:**

- `tests/integration/network-service.sh`: all 31 checks passed (2026-12-01). It runs on a private system bus with a fake NetworkManager (`lib/fake_networkmanager.py`), so the user's connections are never touched.
  - Without NetworkManager: status `unavailable`, connectivity `unknown`, no devices or primary connection, and a warning logged.
  - Connectivity follows changes (none, then full).
  - Wired: the device is listed, and the primary connection takes the profile name and 1000 Mb/s.
  - Wi-Fi: a disconnected device, then connected with SSID and signal 70. Wired stays primary while connected. The signal follows a change to 40. With the cable down, the primary falls back to Wi-Fi. The Wi-Fi switch follows. Disconnecting leaves no primary, and removing the device leaves `wifi` null. Wired comes back as primary.
  - When NetworkManager stops, devices disappear and the primary connection is null.
  - Interface, profile and network names never appear in the log. The fake refuses to start without the private-bus marker, and the user's `nmcli` device state is unchanged.
- Real system, read-only (headless shell): connectivity `full`, primary `wired` on `enp6s0`, "Conexión cableada 1", 1000 Mb/s, and no Wi-Fi device. This matches `nmcli` (`full`; `enp6s0:connected:Conexión cableada 1`; Wi-Fi hardware missing). `tailscale0` and `lo` are not listed because Quickshell 0.3.2 only handles Ethernet and Wi-Fi.
- `tests/services/network/tst_networkLogic.qml`: 5 tests.
- `scripts/run-nested.sh --check 8 --temp-config`: PASS. `scripts/check.sh`: 26 passed, 0 failed.
- Not done: toggling the user's connection, which would cut their network (it is wired only); the fake NetworkManager covers connect and disconnect. Real Wi-Fi was not tested, because this machine has no Wi-Fi hardware.
- Limits of Quickshell 0.3.2, documented in `DESIGN_PATTERNS.md` §11: no IP address, traffic or VPN state, and after a start without NetworkManager the shell has to restart.

## P3-012 — Network Addresses

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P3-007

**Description:**

IP addresses per interface, and on the primary connection, through iproute2 (`COMPONENT_SPECS.md` §14.2: local IP address). Quickshell.Networking 0.3.2 does not provide them. Added at the user's request after P3-007 (2026-12-01). Traffic and connection speed (§14.2) are deferred to Phase 4, together with the dashboard that shows them.

**Acceptance criteria:**

- [x] Every interface except loopback is listed with its global IPv4 and IPv6 addresses, including VPN and tun interfaces that Quickshell does not list.
- [x] The primary connection carries its device's first IPv4 and IPv6 address.
- [x] Changes are event-driven through `ip monitor address`, with no polling. A monitor that exits is restarted with backoff, and changes made meanwhile are not lost.
- [x] Long-running commands go through a shared core component with the same safety rules as `CommandRunner`.
- [x] Addresses are never logged.

**Validation:**

- Integration test in an isolated network namespace with dummy interfaces; runtime comparison with `ip` on the real system, read-only.

**Evidence:**

- `core/CommandStream.qml`: long-running commands, line by line, restarted with backoff. `tests/integration/command-stream.sh`: all 21 checks passed (2026-12-01).
  - Lines are delivered in order, and a long line is cut at `maxLineChars`.
  - Disabling stops the process, and it is not restarted afterwards.
  - A command that exits at once is restarted 5 times in 2.2 s (200, 400, 800 ms…), with one warning.
  - A missing program becomes `unavailable` and never starts. An empty command is an `error`.
- `tests/integration/network-addresses.sh`: all 18 checks passed (2026-12-01). It runs inside `unshare -rn`, where only its own dummy interfaces exist, so the user's interfaces are neither seen nor changed.
  - Addresses are read at startup, and loopback is left out.
  - A new interface, an IPv4 address and a global IPv6 address appear; link-local is left out. A second, VPN-like interface appears.
  - With the fake NetworkManager, the primary connection carries `10.9.0.2` and `2001:db8::2`, and its IPv4 becomes null when the address is removed.
  - After the `ip monitor` process is killed, it is restarted, and an address added while it was down is picked up.
  - A removed interface disappears. Addresses never appear in the log, and the monitor stops with the shell.
- Real system, read-only: `enp6s0` with `192.168.1.46/24` (the primary connection's `ipv4`), and `tailscale0` with its IPv4 and IPv6. This matches `ip -j address`.
- `tests/services/network/tst_networkLogic.qml`: 7 tests, including parsing and the validation of names and addresses. `scripts/check.sh`: 30 passed, 0 failed. `scripts/run-nested.sh --check 8 --temp-config`: PASS.
- Not tested: `ip` missing from the system. The program lookup is the same as `CommandRunner`'s, which `command-runner.sh` covers, and `command-stream.sh` covers a missing program.

## P3-008 — Bluetooth Service

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-009

**Description:**

Adapter and device state through `Quickshell.Bluetooth` (BlueZ) (`COMPONENT_SPECS.md` §15).

**Acceptance criteria:**

- [x] Adapter power and discovery state, and paired and connected devices with battery where reported, follow changes live.
- [x] Power, connect and disconnect requests go through the service. Pairing uses the system's agent workflow and is deferred to Phase 4.
- [x] Without BlueZ, the status is `unavailable`.

**Validation:**

- Runtime: compare with `bluetoothctl`, and power-cycle the adapter only with the user's agreement.

**Evidence:**

- `tests/integration/bluetooth-service.sh`: all 46 checks passed (2026-12-01). It runs on a private system bus with a fake BlueZ (`lib/fake_bluez.py`), so the user's adapter and devices are never touched.
  - Without BlueZ: `initializing`, then `unavailable` after 3 s, with no adapter and no devices. The power request is refused, and a warning is logged.
  - Adapter: name, power, state and discovery flags. A power-off made from outside is followed.
  - Devices: paired devices are listed and an unpaired one is left out. Type comes from the icon. A connected device is listed first. Battery appears, follows a change and disappears with `Battery1`.
  - Requests: power on reaches BlueZ as `Powered=true`. Connect and disconnect reach the right device, and lower-case addresses are accepted.
  - Refused, with no call reaching BlueZ: connect while off, connect when already connected, disconnect when not connected, an unpaired device, an unknown or malformed address, a bad power value, and power on under rfkill.
  - Power-off disconnects the devices. A removed device disappears. When BlueZ stops, the adapter goes and the status becomes `unavailable`.
  - Names and addresses never appear in the log. The fake refuses to start without the private-bus marker, and the user's `bluetoothctl show` state is unchanged.
- Real system, read-only (headless shell): adapter `hci0` "mao-pc-arch", on, not discovering. The paired "Xbox Wireless Controller" is listed as a disconnected `gamepad` without battery. This matches `bluetoothctl show` and `bluetoothctl devices Paired`.
- `tests/services/bluetooth/tst_bluetoothLogic.qml`: 7 tests.
- `scripts/check.sh`: 33 passed, 0 failed. `scripts/run-nested.sh --check 8 --temp-config`: PASS.
- Real adapter and controller, with the user's agreement (2026-12-01, headless shell on the system bus). After every step, the service agreed with `bluetoothctl`:
  - The Xbox controller was connected with battery 70 %. Powering the adapter off disconnected it. Powering it on brought it back connected.
  - Disconnecting from the shell disconnected it.
  - Connecting from the shell went to `connecting`. After about 25 s BlueZ timed out, because an Xbox controller turns itself off on disconnect, and the state went back to `disconnected`. Quickshell logged the failure as a warning.
  - When the user pressed the Xbox button, the controller reconnected and showed as connected with battery 70 %.
- Note for Phase 4: a failed connect is visible only as `connecting` → `disconnected`, so the UI has to report it from that change.

## P3-009 — Notification Server

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-001

**Description:**

mao-shell as the notification server, through Quickshell's `NotificationServer` (`COMPONENT_SPECS.md` §22, §41: replaces dunst).

**Acceptance criteria:**

- [x] The service keeps notifications with app, summary, body, urgency, actions and expiry, in a bounded history. Bodies are never logged.
- [x] It is developed and tested only under `--private-bus` (P3-001). Taking the name in the real session is part of the authorized production switch.
- [x] When the name is already owned, this is detected and reported instead of fighting over it.

**Validation:**

- Integration test on the private bus with `notify-send`: actions, expiry and replacement.

**Evidence:**

- `tests/integration/notification-service.sh`: all 48 checks passed (2026-12-01). It runs on a private session bus with `notify-send` and `gdbus` as clients.
  - Disabled without the private-bus flags, and disabled when the bus given is the user's own; the name is not claimed in either case.
  - With another owner (`lib/name_holder.py`): `busy`, the owner is reported as "python3", a warning is logged, and nothing is claimed.
  - Serving: the name is owned by the shell's process.
  - Fields: app, summary, body and urgency. The image comes from `notify-send -i`, and `appIcon` from a raw `Notify` call.
  - Critical notifications default to 10 s.
  - Replacement keeps the id, updates the content and does not duplicate the history entry.
  - Dismissal is recorded as `dismissed`; an unknown id is refused. A persistent notification (`-t 0`) never expires. `CloseNotification` from the application is recorded as `closed`.
  - Expiry: an application timeout of 0.8 s is honoured. A normal notification is still there after 4 s and expires at 5 s.
  - Actions are listed, an unknown action is refused, and invoking one reaches `notify-send -A`, which then closes the notification.
  - History: mark all read; bounded to 100 after 105 notifications, newest first; cleared on request.
  - Bodies and summaries never appear in the log. The name holder refuses to start outside the private bus. The owner of the name on the user's bus is unchanged, and the name is released when the shell stops.
- `scripts/run-nested.sh --check 8 --temp-config --private-bus`: PASS. The shell owns `org.freedesktop.Notifications` on the private bus only, with no names on the user's bus.
- `scripts/run-nested.sh --check 6 --temp-config` (real session bus): PASS, and the log shows "notification server disabled".
- `tests/services/notifications/tst_notificationLogic.qml`: 6 tests. `scripts/check.sh`: 35 passed, 0 failed.
- Finding for the production switch: on the user's bus the name usually has no owner, because dunst (`/usr/share/dbus-1/services/org.knopwob.dunst.service`) and Plasma (`org.kde.plasma.Notifications.service`) are D-Bus activated on demand. The switch has to account for activation, and not only for a running dunst.

## P3-010 — Update Checks

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P3-002

**Description:**

Official repository and AUR update counts (`COMPONENT_SPECS.md` §17), without root.

**Acceptance criteria:**

- [x] AUR updates come from `yay -Qua` through the process helper, every 3 hours, with a timeout and a cached last result.
- [x] Official updates need `checkupdates` (package `pacman-contrib`). Its installation was a user decision: the user installed it on 2026-12-01. Without it, that source is `unavailable`.
- [x] The mao-shell version check (`COMPONENT_SPECS.md` §35.8) is out of scope here.

**Validation:**

- Unit tests for output parsing.
- Runtime check of `yay -Qua` with no network and with updates available.

**Evidence:**

- `services/updates/UpdateService.qml` and `updatesLogic.js`.
- `tests/integration/update-service.sh`: all 46 checks passed (2026-12-01). The shell runs with a PATH that holds only `qs`, `sh` and fake `checkupdates` and `yay` (`lib/fake-update-tool`), so the real tools are never run by the test.
  - First check: it runs after the 5 s startup delay. Official updates are parsed and a garbage line is ignored. AUR updates are parsed with their ages. A package in both lists is counted once (4, not 5). Official packages get no age. The next check is due in 3 h. `yay` is called with `-Qua --color never` only. The cache is written.
  - Restart: the result comes back from the cache, and no new check runs before it is due.
  - Failed check: the last valid official result is kept. AUR stays ok, and `checkFailed` is set. Retries come after 15 and then 30 minutes. The failure is logged and cached.
  - No updates (`checkupdates` exit 2, a silent `yay` exit 1): both sources are ok, with 0 pending and the 3 h interval again.
  - A second check while one is running is refused.
  - Missing `yay`: AUR is `unavailable`, which is not a failure. `yay` is found again once installed. Without both tools the status is `unavailable`.
  - An invalid cache is reported, a fresh check runs and the cache is rewritten.
  - The user's update cache is untouched, and the fake refuses to run outside the test.
- Real system, read-only (headless shell, temporary cache): 148 official and 6 AUR updates, 154 in total, the next check in 3 h. This matches `checkupdates | wc -l` (148), `yay -Qua | wc -l` (6) and no package in both.
- `tests/services/updates/tst_updatesLogic.qml`: 6 tests, including the parsing of real output lines and the validation of package names. `scripts/check.sh`: 37 passed, 0 failed. `scripts/run-nested.sh --check 8 --temp-config`: PASS.
- `--temp-config` does not isolate the cache, so dev runs share `~/.cache/mao-shell/updates.json`, the shell's own cache, with the production shell. The nested check created it on 2026-12-01.
- Not done: the update age of official packages (§17.3). It needs the sync databases' build dates, and until a reliable source is in place none is shown rather than a guessed one. A run with no network was simulated by the fake's failure mode, not by cutting the user's network.

## P3-011 — Phase 3 Review and Completion

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-001 to P3-010, P3-012

**Description:**

Verify the ROADMAP Phase 3 completion criteria and record the phase as complete.

**Acceptance criteria:**

- [x] All P3 tasks are completed with evidence.
- [x] ROADMAP Phase 3 completion criteria are verified one by one.
- [x] `check.sh --runtime` passes on a clean tree.
- [x] Phase 4 prerequisites are confirmed.

**Validation:**

- Clean validation run and review of all P3 evidence.

**Evidence:** Phase 3 completion report (2026-12-02; Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Tasks:** P3-001 to P3-010 and P3-012 are `COMPLETED`, each with recorded evidence. Their evidence was reviewed, not re-executed beyond the runs below.
- **Clean validation run:** the working tree was clean at `3c385a2`. `scripts/check.sh --runtime` gave 38 passed, 0 failed:
  - qmllint (59 QML, 19 JS), `bash -n` ×20, ShellCheck;
  - 187 unit test results in 20 files;
  - 14 integration tests;
  - the runtime check with three hotplug cycles.
- **First run failed** (at `ef6db26`, 37 passed, 1 failed): `audio-service.sh`, "user's WirePlumber state untouched".
  - Only the modification time of `stream-properties` had changed; its size was the same and no test device was in it.
  - The time matches the start of the user's `cava` (08:44:21). The unmodified test then passed four times in a row, so the cause is most likely the user's own stream activity.
  - The check now leaves out `stream-properties`, which WirePlumber rewrites for any application's stream, and also requires that no test device appears in any file.
  - A Python bytecode file tracked by mistake was removed from Git.
- **Static audit** (core, services, modules, components):
  - External commands go through `CommandRunner` or `CommandStream` with argument arrays, except the theme service's `mkdir -p` (also an argument array). `sh -c` appears only with fixed scripts; no values are interpolated.
  - No `sudo` or `pkexec`. The only blocking call is the configuration file load at startup.
  - The system metrics timers run only with consumers. Other repeating work is event-driven or the three-hour update schedule.
  - No colour literals outside `FALLBACK_PALETTE`. UI modules use system state only through services; the bar's `HyprlandFocusGrab` is a surface concern.
  - Services write only `config.json` and the update cache, plus the palette's cache directory.
- **ROADMAP Phase 3 completion criteria:**
  - *Supported integrations operate correctly in the detected environment:* each service was compared with the real system in its task (`top`, `nvidia-smi`, `wpctl`, `busctl`, `nmcli`, `ip`, `bluetoothctl`, `checkupdates`, `yay`). In today's nested run, audio, media, network, Bluetooth and updates were `ready`. The notification server works on a private bus and is `disabled` in the real session, as specified.
  - *Missing dependencies are handled gracefully:* per-service tests, plus a headless run with no session or system bus, PipeWire, Hyprland, `nvidia-smi`, `ip`, `yay` or `checkupdates` at once. The shell stayed up; audio, network, Bluetooth and updates were `unavailable`, each warning was logged once, and nothing was retried in a loop.
  - *External processes execute asynchronously:* see the static audit; timeouts, overlap and cancellation are covered by `command-runner.sh`.
  - *Failures in one integration do not destabilize unrelated services:* in the same run, configuration and theme stayed `ready`, and the bar (which cannot load offscreen) failed in isolation. `network-service.sh`, `audio-service.sh` and `bluetooth-service.sh` cover daemons that stop at runtime.
  - *Resource usage remains controlled:* idle shell in the nested Hyprland with every service loaded: 0 CPU ticks over 20 s, RSS 411 MB (394 MB in Phase 2), 13 threads, one child process (`ip monitor address`). Not a baseline; budgets are set in Phase 6.
  - *Host-system modifications require explicit authorization:* none are made. The notification name is never claimed on the user's bus, and `pacman-contrib` was installed by the user.
- **Scope notes:**
  - Hardware hotplug: monitors, network interfaces, Bluetooth devices, media players and PipeWire restarts are followed live. Hotplugged physical audio devices were not tested.
  - Traffic, VPN state and pairing are Phase 4.
- **Blockers:** none critical.
- **Carried forward:**
  - The production switch (notification name with D-Bus activation, Waybar, the proposed binds) needs authorization.
  - Wi-Fi was tested only with a fake NetworkManager (no Wi-Fi hardware).
  - `MediaService` always reports `ready`: without a session bus it shows no players instead of `unavailable`.
  - After a start without NetworkManager, the shell must restart to see it (Quickshell 0.3.2).
  - The age of official updates (§17.3) has no reliable source yet.
  - `--temp-config` does not isolate the cache.
  - Phase 2's unchecked items still stand (hover on an `autohide` bar with a panel, physical monitor hotplug and orientation, high-contrast visuals, text scale).
- **Phase 4 prerequisites:** confirmed.
  - The services needed by the launcher-independent interfaces (audio, media, network, Bluetooth, metrics, notifications, updates, workspaces) exist with status and IPC, and their requests are validated.
  - Panels, widgets, buttons, focus handling and shortcuts exist from Phase 2.
  - Still to be built in Phase 4: full-screen overlays, application listing, wallpaper management and the tray. Phase 4 must be planned in detail before implementation.

---

# 11. Active Phase — P4: Core User Experience

**Objective:** The main user-facing functionality of mao-shell, on the services of Phase 3 (`ROADMAP.md` Phase 4).

**Phase status:** IN PROGRESS (planned 2026-12-02).

**Phase numbering:** on 2026-12-02 the mao Assistant phase was inserted as Phase 6. Completed tasks written before that date call Reliability "Phase 6" and Installation "Phase 7"; they are now Phases 7 and 8.

**Planning inputs** (inspected 2026-12-02, read-only):

- **Present:** `awww` 0.12.1, `waypaper`, `rofi`, `flameshot`, `cliphist`, `grim`, `qalc`, `pavucontrol`, `nm-connection-editor`, `kitty`, `dolphin`, ImageMagick.
- **Missing:** `fd`, `ddcutil`, `brightnessctl`, `powerprofilesctl`, `blueman-manager`, `qt6-imageformats`. No Wi-Fi hardware and no battery.
- **Quickshell 0.3.2 provides** (type information): `DesktopEntries`, `SystemTray`, DBus menus, networking `connectWithPsk` and `scannerEnabled`, Bluetooth `pair`. No Bluetooth agent was found.
- **Wallpaper:** 1,891 images in `~/wallpaper-downloader/pics`. The existing script (`~/.config/hypr/scripts/main_select_walpapper.sh`, `SUPER + D`):
  - is interactive (rofi) and takes no image argument;
  - sets only the focused monitor;
  - uses `sudo` for the rEFInd and SDDM themes, and runs `wallust_colors.sh`, which restarts Waybar.
- **Binds in use** that conflict with §29.3: `SUPER + C` (close window). `SUPER + Space`, `A`, `W`, `X` and `SUPER + SHIFT + E` are not in `keybindings.lua`. The final binds are proposed in `docs/HYPRLAND_INTEGRATION.md`, not applied.

**Principles for this phase:**
- Modules use services only, never commands or daemons directly.
- All work runs in the nested Hyprland, with fakes and private buses. Waybar, rofi, dunst and the user's configuration are untouched.
- Each surface ships with keyboard use, focus, missing-dependency and error states.
- Visual refinement is Phase 5.

**Out of scope:**
- The production switch (an authorized step, still pending).
- Assigned to later phases on 2026-12-02 (user decision): audio visualizer (§12), lock screen (§30), automations (§28), custom launcher actions (§19.9) and usage statistics (§33) in Phase 5; mao Assistant (§27) in Phase 6; diagnostics (§32) and disk cleanup (§42) in Phase 7.

**Pending decisions:**
- ~~Icon source (P4-002).~~ Resolved 2026-12-02: a small SVG set of our own in `assets/icons/`, coloured by the theme.
- ~~Wallpaper apply mechanism (P4-018).~~ Resolved 2026-12-02: mao-shell runs `awww` for all monitors and then the Wallust script; rEFInd and SDDM are not updated for now. The user's script is not modified. `wallust_colors.sh` reads the wallpaper path from `~/.config/hypr/scripts/.current_wallpaper_path` and restarts Waybar, so the exact steps are shown for authorization before they first run on the real session.
- **rEFInd and SDDM backgrounds** (requested 2026-12-02): a settings section to edit them. It needs root for system files, so it is designed and authorized separately and is not part of P4-018 or P4-019 yet.
- **Command mode** (P4-006): decided 2026-12-02 that almost everything that is no danger to the system is allowed. It is read as a broad allow-list (§19.5), without a shell, privilege escalation or destructive commands. The concrete list is shown to the user before implementation.
- ~~Geolocation and weather providers (P4-015).~~ Resolved 2026-12-02: ip-api.com for geolocation (about 45 requests per minute, non-commercial; its free endpoint is plain HTTP, to be verified and stated in the settings). Weather uses a free provider, Open-Meteo by default (§16.3), and the user can switch to another provider. The refresh interval is recorded in P4-015. Changed 2026-12-04 to ipwho.is over HTTPS (P4-015).
- ~~Placement of the unassigned sections.~~ Resolved 2026-12-02 (see Out of scope; clipboard and files are P4-024 and P4-025).
- ~~Settings surface and scope (P4-019).~~ Resolved 2026-12-04 (user decision): a normal Hyprland window (`FloatingWindow`), not a panel; the work is split. P4-019 is the window, navigation, search, IPC and the simple sections; notifications (P4-026), icons (P4-027), bars and widgets (P4-028) and shortcuts (P4-029) follow as separate tasks.

**Task order:** (P4-001, P4-002) → P4-003 → P4-004 → P4-007 → (P4-008 to P4-015 in any order) → P4-016 → P4-017 → P4-019 → (P4-026 to P4-029) → (P4-005, P4-006, P4-018, P4-020, P4-022, P4-024, P4-025) → P4-021 → P4-023.

## P4-001 — Translations

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-011

**Description:**

User-visible text separate from QML, before Phase 4 adds most of it (`COMPONENT_SPECS.md` §34.9).

**Acceptance criteria:**

- [x] JSON files for Spanish and English in `translations/`, loaded through the configuration service.
- [x] The language follows the system, falls back to Spanish, and can be set and persisted in the configuration; changes apply live.
- [x] Missing keys fall back predictably and are logged once; parsing and lookup are unit tested.
- [x] Existing user-visible text uses it, and dates and numbers are locale-aware.

**Validation:**

- Unit tests; headless integration test of detection, override, missing key and invalid file.

**Evidence:**

- `services/config/TranslationService.qml` and `translationLogic.js`, `translations/es.json` and `en.json`, setting `language`; documented in `DESIGN_PATTERNS.md` §5. The workspaces, window title and clock widgets use it.
- `tests/services/config/tst_translationLogic.qml`: 6 tests.
- `tests/integration/translation-service.sh`: all 34 checks passed (2026-12-02). They cover:
  - both languages having the same keys and placeholders, and every key used in the code existing;
  - `es_ES`, `en_GB`, `fr_FR` and `C` system languages, with their dates;
  - live override, persistence and an unsupported language;
  - missing keys logged once, non-text entries, and invalid, repaired and missing files.
- Nested run with a screenshot: the clock panel shows "2 de diciembre de 2026".
- `scripts/check.sh --runtime`: 40 passed, 0 failed.
- Not covered: plural forms, which come with the first text that needs them.

## P4-002 — Icons and Control Primitives

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-011

**Description:**

The icon style (§8.7) and the shared controls the next tasks need (`DESIGN_PATTERNS.md` §2).

**Acceptance criteria:**

- [x] Our own SVG set in `assets/icons/`, under the project licence, coloured by theme tokens.
- [x] An icon component with accessible labels and theme colours; state is not shown by colour alone.
- [x] Toggle, slider, circular dial, text field and scrollable list, with keyboard use, visible focus, disabled state and reduced motion.
- [x] The user can replace icons and always return to the base ones (added 2026-12-02).
- [x] Requested values and reported state stay separate, so a control never claims an unconfirmed change.

**Validation:**

- Unit tests of the logic; `ComponentPreview` screenshots; keyboard check in the nested session.

**Evidence:**

- `assets/icons/`, `Icon`, `Toggle`, `Slider`, `Dial` (on `RangeInput`), `TextField` and `ScrollList`; documented in `DESIGN_PATTERNS.md` §2. Preview: `tests/visual/ControlsPreview.qml`.
- Unit tests: `tst_rangeLogic.qml` (6) and `tst_iconLogic.qml` (2, including that every icon name loads).
- Nested run, screenshots reviewed (2026-12-02): every icon and tone, and each control normal, disabled, busy and with an error. Not saved to the evidence directory.
- Keyboard in the nested session (`hl.dsp.send_shortcut`): Space on the toggle; Right, Home and Page Up on the slider; End and the focus ring on the dial; typing and Return in the field; Down, Page Down, Return, End and Up in the list; Tab order, skipping a disabled toggle. The values read over IPC matched.
- A toggle confirmed one second later followed its reported state.
- The user checked the pointer in the nested session and approved the style (2026-12-02).
- Icon replacement and return to the base icons, added at the user's request: `IconService`. `tests/integration/icon-service.sh`: 33 checks passed. `tst_iconOverrideLogic.qml`: 3 tests. Screenshot: a black and a blue replacement take the theme colours. The settings page for it is part of P4-019.
- `scripts/check.sh --runtime`: 42 passed, 0 failed.

## P4-003 — Overlays, Lateral Panels and Subpanels

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-002

**Description:**

Shared surfaces for the launcher, dashboards and dialogs (§7, §21.2–21.3), extending `PanelService`.

**Acceptance criteria:**

- [x] Full-screen overlay host with scrim, on the focused monitor, created only while open.
- [x] Lateral panel with fixed navigation sidebar and stable dimensions; at most two subpanels, the oldest closing when a third opens, with back navigation.
- [x] Confirmation dialog for destructive actions; its default focus is never the destructive choice.
- [x] Escape, click outside and focus return behave the same everywhere; one main surface is open at a time.
- [x] Closes cleanly when its monitor is removed.

**Validation:**

- Unit tests of the panel logic; headless IPC test; nested run with hotplug and screenshots; manual pointer check by the user.

**Evidence:**

- Unit tests: `tst_panelLogic.qml` (subpanels, views, monitor removal, dialog defaults) and `tst_lateralLogic.qml`. Headless: `tests/integration/panels.sh` with `tests/visual/SurfacesPreview.qml`.
- Nested run with a private bus (58 s, PASS, no warnings):
  - the surface windows exist only while open (`hyprctl layers`), and an overlay without a monitor opens on the focused one;
  - Escape closes one level at a time, and focus returns to the window;
  - Return on the destructive dialog answers `false`, and Tab then Return answers `true`;
  - a panel with a pending dialog on a virtual output closes and cancels it when the output is removed;
  - opening one surface closes the other.
- Screenshots of overlay, lateral panel, subpanels, dialogs and hotplug reviewed (kept in the session scratchpad only).
- Pointer check by the user (2026-12-02): everything worked as described.
- Added at the user's request: Escape closes the subpanel under the pointer, and a click on an empty part of the main panel closes the subpanels. The same item structure passed a throwaway QtTest with simulated pointer and Escape (hover also over buttons). In the nested run, Escape closed the newest subpanel when the pointer was on none. `hyprctl` cursor moves send no pointer events there, so the real panel was left to the user's check.
- Pointer check of those two changes by the user (2026-12-02): correct.

## P4-004 — Launcher: Applications

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-003

**Description:**

Launcher window and application search (§19.1–19.2).

**Acceptance criteria:**

- [x] Opens by IPC and global shortcut with the search field focused and applications shown at once.
- [x] Applications come from `DesktopEntries`; the list filters live and is ordered by locally persisted usage counts.
- [x] Icon, name and description; empty state; keyboard use; launching closes the launcher.
- [x] Terminal applications use the detected terminal; arguments are never joined into a shell string.

**Validation:**

- Unit tests of matching and ordering; integration test with temporary desktop entries; nested run; opening time measured.

**Evidence:**

- Unit tests: `tst_applicationLogic.qml` (search, order, usage file, terminals, commands) and `tst_launcherLogic.qml`.
- `tests/integration/application-service.sh` with temporary desktop entries only: hostile arguments stay apart, terminal, working directory, usage order and persistence, disabled collection, entries added and removed, missing terminal, broken usage file.
- Nested run (private bus): global shortcut, 54 applications, filtering, empty state, arrows and Page Down, Escape, and Enter launching kitty in the nested session and closing the launcher.
- Opening time, request to first frame with the list: 67 ms the first time, 42, 44, 49 and 61 ms afterwards.
- Reopening a focused text field makes Qt log a text-input warning (`enableSurface`); typing works, and it was added to the known noise.
- Limitation: a detached launch cannot report that the program failed afterwards.
- Pointer and look check by the user (2026-12-02): correct.
- The user saw windows covering each other in the nested session. It also happens there without mao-shell: the nested config did not suppress maximize requests, unlike the user's. The rule was added to `run-nested.sh`.

## P4-005 — Launcher: Calculator and File Search

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-004

**Description:**

Prefix modes `c` and `f` (§19.3–19.4).

**Acceptance criteria:**

- [x] The calculator handles arithmetic, parentheses, percentages and powers with its own parser (no `eval`); errors do not close the launcher and results are not copied.
- [x] File search covers the home directory with hidden files, substring and fuzzy matching, bounded results and cancellation of stale searches, through `CommandRunner`.
- [x] Files open with their default application; file names are data, never shell text, and are not logged.

**Validation:**

- Unit tests with hostile names and expressions; integration test on a temporary home; search cost measured.

**Evidence:**

- [x] `modules/launcher/calculatorLogic.js` (parser, `format`, mode `c `) and the calculator view in `LauncherView.qml`; `services/files/FileService.qml` and `fileSearchLogic.js` (mode `f `), new directory `services/files/` (DESIGN_PATTERNS §20). IPC `launcher open <text>`.
- Unit tests: `tst_calculatorLogic.qml` (9: arithmetic, powers, percentages, errors, hostile input such as `alert(1)`, `$(reboot)`, 300 characters and 100 nested levels), `tst_fileSearchLogic.qml` (8: glob and shell text in queries, NUL output with newlines in names, ranking).
- Integration: `file-service.sh` on a temporary home with hostile names (`$(touch PWNED).txt`, `-rf`, `star*[x].md`, a newline): substring, fuzzy, path and hidden matches, the result limit, only the latest of three quick queries answered, `xdg-open` (fake) given one absolute path, a non-result refused, nothing executed and no names in the log. `check.sh`: 57 passed.
- Search cost on the real home (660,000 entries, read only, headless, names not printed): first results about 100 ms, complete 0.3–2.4 s depending on the query; a full `find` pass is about 1.3–1.6 s, so the first pass is limited to four folder levels.
- Nested run (over IPC `launcher open`): "f hyprland" gave 27 results; switching to the calculator and closing the launcher cancelled the search. The first run found that the view read a not yet updated binding when the text changed (fixed: the query is read from the text). Screenshots could not be taken: the nested window was behind another window.
- User check (2026-12-05): everything tested works very well.

## P4-006 — Launcher: Global Search, Quick Actions and Command Mode

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-004, P4-007

**Description:**

Settings, modules, devices and actions in search, and the allow-listed command mode (§19.5–19.8).

**Decisions (user, 2026-12-05):** the command allow-list is system information (`uptime`, `date`, `cal`, `df`, `free`, `lsblk`, `uname`, `whoami`, `sensors`, `nvidia-smi`, `fastfetch`) and network information (`ip` read only, `ping` with at most 5 packets); packages and desktop commands are left out. Commands get no input and stop after 15 s; interactive programs are refused.

**Acceptance criteria:**

- [x] The allow-list is agreed with the user before implementation; anything else is rejected with an explanation.
- [x] Commands run without a shell, with stdout, stderr, exit code, timeout, cancellation and per-session history.
- [x] Quick actions go through services; destructive ones use the confirmation dialog.
- [x] No web results.

**Validation:**

- Unit tests of the allow-list and argument handling; integration test with fake commands.

**Evidence:**

- [x] `services/applications/CommandModeService.qml` and `commandModeLogic.js` (allow-list, word splitting, per-command option rules, `ip` read only, `ping` count), `modules/launcher/CommandView.qml`; `modules/launcher/launcherActions.js` and the actions in `LauncherView.qml`. Settings in search were already done in P4-019; files stay behind the `f ` prefix (P4-005), so a plain search never walks the home folder.
- Unit tests: `tst_commandModeLogic.qml` (9: allowed lines, refused options such as `date -s`, `nvidia-smi -pm`, `ip addr add`, `ping -f`, chained or quoted shell text), `tst_launcherActions.qml` (4).
- Integration: `command-mode.sh` with fake commands: arguments arrive as typed and `$HOME` is not expanded, stdout, stderr and exit code kept, escape sequences removed, `-c 4` added to ping, refused and missing commands explained and never run, one command at a time, cancel, `help` and `clear`. `check.sh`: 59 passed.
- Nested run: `uname -sr`, `df -h /` and `ping -c 1 127.0.0.1` ran (exit 0), `rm -rf ~` was refused; no QML errors. Screenshots could not be taken (the nested window was behind another window).
- Not verified on screen: running a quick action with Enter (same service calls as the dashboard and Control Center).
- User check (2026-12-05): everything works as described.

## P4-007 — Power Menu

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-003

**Description:**

Suspend, reboot, shutdown and log out (§18).

**Acceptance criteria:**

- [x] A session service owns the actions, through logind and Hyprland, and reports failures.
- [x] Reboot and shutdown need confirmation; suspend and log out follow §18; hover never acts.
- [x] The lock screen action is hidden until a lock screen integration exists.

**Validation:**

- Integration test against fakes only: the user's session is never suspended, ended or rebooted by a test.

**Evidence:**

- Log out asks for confirmation (user decision, 2026-12-02; §18 updated).
- Unit tests: `tst_sessionLogic.qml`. `tests/integration/session-service.sh` with a fake logind on a private system bus: availability, confirmation and cancelling, the three calls, failures (inhibited, denied, other), dry run, no logind.
- Nested run with the dry run checked first: shortcut, arrows, Return on the focused Cancel, Tab and Return to accept (logged, not executed), suspend direct. Screenshots reviewed.
- Not run: the real actions and the real Hyprland exit, by design. No test exercises the log out dispatch.
- User check (2026-12-02): correct, except that the arrows sometimes jumped very fast between the first and last option. Not reproduced: simulated presses moved one step each. Arrows now move one step per press, ignore key repeat and wrap around (user request).
- The user then found that it happens after using the pointer. With an emulated pointer and keyboard (nested compositor only), hover and keyboard focus were two separate highlights, and a held key repeated about 25 times per second; the fast jumping itself was not reproduced. Pointer and arrows now share one selection, key repeat is ignored, and arrow events and keyboard focus changes are logged at debug level.
- Second user check (2026-12-02): it still happens occasionally; the user suspects the nested debug session. The log of that run (17:09) shows no run of unexpected steps: presses 170 ms or more apart, each from where the last left off or where the pointer could have moved it, repeats ignored, and the window kept the keyboard focus. So the selection did not jump, and the flicker is most likely stale frames of the nested compositor (not proven).
- To recheck in the real session at the production switch (P4-023 review).

## P4-008 — Performance Indicators and Dashboard

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-002

**Description:**

CPU, RAM and GPU in the bar and the performance dashboard (§10).

**Acceptance criteria:**

- [x] Bar widgets acquire metrics only while visible.
- [x] Per-core use and fan sensors are added to the service when available; unavailable metrics are hidden.
- [x] Hover opens the contextual dashboard, which never changes state.

**Validation:**

- Unit tests with captured samples; nested screenshots; polling cost measured.

**Evidence:**

- Unit tests: `tst_metricsLogic.qml` (cores, fans, GPU fan) and `tst_performanceLogic.qml`.
- Nested run (private bus, emulated pointer): hover opens the dashboard and leaving closes it; 12 cores, CPU, GPU and NVMe temperatures; screenshot reviewed. Polling stops when the bar is retracted or hidden and resumes when it is revealed.
- Cost of the shell process and its finished children: 22 ticks in 20 s with the bar visible (about 1.1 % of one core), 23 in 10 s with the dashboard open (2.3 %), 0 in 10 s retracted.
- This machine has no hwmon fans, so fan RPM is covered by unit tests only.
- User check (2026-12-02): works well; the bar icons were too small. They are now 22 px instead of 15 and use the text colour, with the value next to the icon and in normal text size (new icon size `md`). Screenshot reviewed.

## P4-009 — Audio and Media Controls

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-002

**Description:**

Bar widgets and dashboards for audio and media (§11, §13).

**Acceptance criteria:**

- [x] Speaker and microphone indicators; click toggles mute; dashboard with volume dial and device selection.
- [x] Media widget with title, artist, cover and state; dashboard with controls and player selection, honouring capabilities.
- [x] Covers load asynchronously at bounded size; missing covers have a fallback.
- [x] State follows external changes live.

**Validation:**

- Nested or headless runs with the private PipeWire and fake players; real audio and players only with the user's agreement.

**Evidence:**

- Unit tests: `tst_audioWidgetLogic.qml`, `tst_mediaWidgetLogic.qml` and `tst_mediaLogic.qml` (selection, raise). `media-service.sh`: raise and player selection.
- `run-nested.sh --fake-media`: private PipeWire and two fake players; the user's volume was unchanged after the run.
- Nested runs with an emulated pointer: hover opens each dashboard without changing state; a click on the speaker, microphone or play/pause acts and does not pin; a click on the percentage or the track pins; a dial drag outside the panel keeps it open until release; changes made with `wpctl` and by the players are shown live; a 1200x1200 cover and a missing one (fallback); long title elided; vertical bar. Screenshots reviewed.
- Fixed on the way: the audio widget stayed hidden when audio arrived after it was created.
- User feedback (2026-12-02): likes it and asked for the playback time. Added to the media dashboard (bar, elapsed and total; unknown lengths show only the elapsed time), with unit tests, `media-service.sh` (seek and advance) and a reviewed screenshot. Several panels at once is in the backlog (`ROADMAP.md` §11).
- User feedback (2026-12-02): asked to seek too. The bar is a slider when the player allows it and sends one request on release.
- User check (2026-12-02): approved ("todo bien"), playback time and seeking included.
- Not recorded: http(s) covers and real players were not tested by the agent.

## P4-010 — Network Controls

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-002

**Description:**

Network indicator, dashboard and Wi-Fi and VPN controls (§14).

**Acceptance criteria:**

- [x] Indicator and dashboard with type, name, address and traffic; traffic is read only while shown.
- [x] Wi-Fi list, switch, connect, disconnect and forget through `Quickshell.Networking`; passwords are never logged, persisted or passed on a command line.
- [x] VPN state; controls only where a safe interface is verified.
- [x] Failures are reported; Wi-Fi controls are hidden without Wi-Fi hardware.

**Validation:**

- Extended fake NetworkManager; the user's connection is never toggled. Real Wi-Fi cannot be tested here.

**Evidence:**

- Unit tests: `tst_networkLogic.qml` (VPN, traffic, security, sorting, password, request outcome) and `tst_networkWidgetLogic.qml`.
- `network-service.sh` on the extended fake NetworkManager: list, wrong and right password, saved and open networks, disconnect, forget, switch, a refused request, scanning and traffic only while consumed. Names and passwords are not in the log, and the user's NetworkManager state is unchanged.
- `run-nested.sh --fake-network`, with an emulated pointer and keyboard: hover, list, wrong password (reported) and right one (connected), Wi-Fi off, cable unplugged. Screenshots reviewed.
- Passwords: sent only to NetworkManager over D-Bus (it stores them, as with any other client). IPC cannot give one. The field is cleared when it is sent.
- VPN: state only. No control interface could be verified here (Tailscale needs operator rights, and there are no NetworkManager VPN profiles), so there are no VPN controls.
- Not tested: real Wi-Fi (no hardware). Enterprise and WEP networks are shown as not supported.
- User check (2026-12-02): all works; asked for names of their own for the connections. Added as aliases in the settings (`network.aliases`), with unit tests and a nested run. At their request the name itself is the control (hover, click or Enter), without a pencil.

## P4-011 — Bluetooth Controls

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-001, P4-002

**Description:**

Indicator, dashboard, device management and pairing (§15).

**Acceptance criteria:**

- [x] Devices by category with state and battery; the indicator never toggles Bluetooth.
- [x] Power, connect, disconnect, remove and discovery, with a failed connect reported (P3-008 note).
- [x] Pairing: Quickshell 0.3.2 exposes `pair` but no agent in its type information, so the agent workflow is investigated first and its limits are shown to the user.
- [x] Discovery stops when the view closes.

**Validation:**

- Extended fake BlueZ; real devices only with the user's agreement.

**Evidence:**

- Agent investigation: neither the qmltypes nor the binary of Quickshell 0.3.2 has a BlueZ agent. `bluetoothctl --agent` on a pipe (5.88, already installed) answers all the questions of §15.5. Limits are in `DESIGN_PATTERNS.md` (Bluetooth).
- `bluetooth-service.sh` on the extended fake BlueZ: discovery only while consumed, every kind of question with right and wrong answers, cancel, power off during a pairing, failed connect, remove. Codes, names and addresses are not in the log, bluetoothctl leaves no history, and the user's adapter is unchanged.
- Unit tests: `tst_bluetoothLogic.qml`, `tst_pairingLogic.qml`, `tst_bluetoothWidgetLogic.qml`.
- `run-nested.sh --fake-bluetooth` with an emulated pointer and keyboard: hover, list, search, wrong and right PIN, code to type, failed connect, remove, power off. Closing the panel during a pairing left discovery on; fixed and rechecked. Screenshots reviewed.
- Real headset with the user's agreement (Nothing Ear, 2026-12-03): found, number comparison asked and accepted, paired, bonded and trusted. It then had no audio and dropped, because pairing opens only the link, which already counts as connected, and the profile connection was skipped. A manual connect gave the audio output and battery (80 %). Fixed: the agent always connects after pairing; covered on the fake. Removed and paired again with the fix: connected with audio and battery by itself, and no address in the service log lines.
- Not tested: several adapters, other real devices.
- User check with the real headset (2026-12-03): the panel is approved.

## P4-012 — Update Indicator

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-001, P4-002

**Description:**

Update widget (§17.2–17.4).

**Acceptance criteria:**

- [x] Icon always shown, with count and the three states distinguishable without colour.
- [x] Hover shows details; age is shown only when reliable.
- [x] Click opens the detected terminal for a manual update; nothing is installed automatically.

**Validation:**

- Fake tools; nested screenshots of every state.

**Evidence:**

- Each state has its own icon: up to date, pending, failed (with the last valid count). Unknown and unavailable use the neutral icon in the muted tone and a text. The age comes only from yay, and only while its last check is valid; official packages have none.
- A click on the indicator opens the terminal; hovering opens the details, which also have the button.
- `update-service.sh` (fake tools, closed `PATH`): yay, pacman without it, a missing terminal, and a check by itself after pacman's log changes. Unit tests: `tst_updatesWidgetLogic.qml`.
- `run-nested.sh --fake-updates`: screenshots of pending, failed and up to date; a click opened kitty with the (fake) update. The real tools were never run.
- Not tested: a real update from the indicator; other terminals.
- User check (2026-12-03): it was at the end of the top bar; moved to its start, first, as §9.1 says. Bluetooth now comes before the network, also as §9.1. The real tools give 208 official and 6 AUR updates; the user's Waybar counts AUR only. The user chose the total for the bar; the panel was checked with the real count (208 + 6 = 214).
- User check (2026-12-03): approved. The media player moved to the center of the bottom bar at their request (§9.2); the visualizer stays in Phase 5.

## P4-013 — Notifications UI and Do Not Disturb

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-003

**Description:**

Notification cards, indicator, history panel and DND (§22, §31.2).

**Acceptance criteria:**

- [x] Cards from the bottom of the right bar, grouped by application, expandable, with actions; hover pauses expiry.
- [x] Indicator with unread count; panel with grouped history.
- [x] History kept seven days, with private file permissions; bodies are never logged.
- [x] DND: manual, temporary and scheduled, with exceptions, persisted.
- [x] Text and images from applications are treated as untrusted.

**Validation:**

- Private bus only: grouping, expiry pause, actions, restart persistence and DND. The real name is not claimed.

**Evidence:**

- Decisions (user, 2026-12-03): urgency from the application; one card per application with "+N", expanded by a click, three at most, on the focused monitor; Do Not Disturb lets critical ones and excepted applications through, for 30 min, 1 h, 2 h, until tomorrow or daily; history on disk with texts.
- `notification-service.sh` on a private bus: persistence and mode 600, seven days, transient left out, untrusted content, expiry pause, Do Not Disturb (manual, temporary, kept after a restart, scheduled and skipped, exceptions, critical). The user's daemon is unchanged.
- Unit tests: `tst_notificationLogic.qml`, `tst_dndLogic.qml`.
- Nested run: screenshots of cards, critical card, actions and panel; an emulated pointer over the cards pauses expiry and leaving resumes it.
- Not verified on screen: an expanded card and the bell in Do Not Disturb. Not covered here: notification sound (§31.1) and turning Do Not Disturb on from the dashboard (P4-016) and the Launcher; schedule times and card settings are edited in P4-019.
- The frame is below fullscreen windows, so cards are not seen over them.
- User check (2026-12-04): looks good; asked how errors and critical ones are told apart. Added kind, importance and rules by application (§22.4), with unit and integration tests. Their editor is part of P4-019.
- User check (2026-12-04): approved.

## P4-014 — System Tray

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-002

**Description:**

Tray widget (§23).

**Acceptance criteria:**

- [ ] Items with icons, states and menus through `Quickshell.Services.SystemTray`; configurable visibility and bar.
- [ ] Behaviour with the existing watcher (`kded6` owned it at the Phase 3 inspection) is verified before implementation; mao-shell does not compete with it.

**Validation:**

- Private bus with a fake item; read-only run on the real session with the user's agreement.

**Evidence:**

- Inspection (2026-12-04): nobody owns `org.kde.StatusNotifierWatcher` on the user's bus now (`kded6` is only activatable) and Waybar has no tray. Quickshell 0.3.2 registers its own watcher only when the name is free and otherwise joins the existing one as a host. So `TrayService` starts on a private bus, or elsewhere only as a host of an existing watcher; without one the status is `noWatcher`. Becoming the real session's watcher is left to the production switch.
- [x] Items with icons (by name and from pixels), states (passive, active, needs attention), tooltips and menus (check marks, separators, submenus, disabled entries, layout changes); right bar by default, placeable on any bar like every widget; `tray.hidden` and `tray.showPassive`, with a chevron for the rest and a hide/show row in each menu.
- [x] Does not compete: `tray-service.sh` checks `noWatcher` without claiming the name, joining a watcher owned by another program without taking it, and that the user's watcher is untouched.
- `tray-service.sh` on a private bus with `fake_tray_item.py`: items, repeated ids, live changes, activate, secondary activate, scroll, menus and triggers, hidden and passive items saved in the configuration, titles not logged.
- Unit tests: `tst_trayLogic.qml`.
- Nested run `run-nested.sh --check 8 --temp-config --fake-tray --screenshot`: passed; both fake icons shown on the right bar; the watcher and host names only on the private bus.
- User check (2026-12-04, `run-nested.sh --temp-config --fake-tray`): the functions work; the fake items' icons are only test icons (real applications bring their own).
- Read-only run on the real session (2026-12-04, user agreed): headless, temporary XDG directories, no PipeWire or system bus, stopped after 3 s. Status `noWatcher`, no items; on the user's bus the shell had only its unique connection, and `org.kde.StatusNotifierWatcher` stayed unowned before and after.

## P4-015 — Calendar and Weather

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-001, P4-002

**Description:**

Clock dashboard with calendar, and the weather service (§16).

**Acceptance criteria:**

- [ ] Open-Meteo by default behind a replaceable service, with a provider setting; IP geolocation (ipwho.is over HTTPS since 2026-12-04); refresh interval recorded before implementation.
- [ ] IP geolocation can be disabled; the location is cached and never logged; manual city or coordinates are supported.
- [ ] Cached results with loading, error, offline and stale states; no request per opening.

**Validation:**

- Unit tests; integration test against a local fake server; one real request with the user's agreement.

**Evidence:**

- Decisions (user, 2026-12-04): refresh every 30 minutes, data marked stale after 1 hour without a successful update; IP geolocation through ipwho.is over HTTPS (no key, 1,000 requests per day, commercial use allowed) instead of ip-api.com, whose free endpoint is plain HTTP only; clock panel with clock, date and month calendar on the left and the weather card (current, hourly strip, five days) on the right.
- [x] Open-Meteo behind `PROVIDERS` in `weatherLogic.js` with `weather.provider` (an unknown provider is reported as an error); geolocation through ipwho.is; refresh 30 min recorded above.
- [x] `weather.autoLocate` can be turned off; `weather.city` (Open-Meteo geocoding) and `weather.coordinates`; the location is cached (mode 600), rounded to two decimals, never logged and not given by IPC.
- [x] Cache with loading, ready, error, offline, noLocation and stale states; the last data stays on failure; opening the panel asks for nothing and a restart reuses the cache.
- `weather-service.sh` against `fake_weather_server.py` on 127.0.0.1: IP location and forecast parsing, private cache, no request on restart, manual refresh reusing the IP location, error and offline keeping the data, stale data, refused geolocation falling back to the city, coordinates without lookup, noLocation, unknown city, live units, provider and enabled, place and coordinates not logged.
- Safety: the integration harness and `run-nested.sh` send weather requests to a closed local port unless `--fake-weather` or `--real-weather` is given; no real request has been made.
- Unit tests: `tst_weatherLogic.qml`; calendar grid, months and age in `tst_clockLogic.qml`.
- Ten weather icons added to `assets/icons/`.
- Nested runs with `--fake-weather`: passed; screenshot of the clock panel (clock, date, calendar starting on Monday with today marked, weather card with hours and five days) reviewed.
- Incident (2026-12-04 09:15): the `--fake-tray` nested session still open from P4-014 hot-reloaded the new code. It had been started before the closed-port default existed, so it made one real round of requests (ipwho.is and Open-Meteo) before the user's agreement and wrote `~/.cache/mao-shell/weather.json` (mode 600; the place was not logged). Found and reported to the user, session stopped. Sessions started since then carry the closed-port default. `run-nested.sh` now deletes the weather cache of `--fake-weather` and `--real-weather` runs whatever the outcome; before, an interrupted interactive run left it in the log directory (leftovers removed).
- Real request: the user ran `run-nested.sh --temp-config --real-weather` (09:41): location from IP and forecast received, status ready, no errors.
- User check (2026-12-04): looks very good. At the user's request the cache written by the incident was deleted.
- Follow-up at the user's request (2026-12-04): more details from the same request (humidity, wind and gusts, pressure, UV with level, visibility, clouds, rain today, sunrise, sunset), added to §16.5, in a 3×3 grid under the current conditions; six new icons. Unit and integration tests extended; nested screenshot reviewed (four columns cut the text, so three). User check with `--fake-weather` and `--real-weather`: looks good. A killed interactive run (Claude Code interrupts with SIGKILL) still left its weather cache; `run-nested.sh` now removes the caches of runs whose nested Hyprland is gone at startup, and runs without a weather option treat the closed-port failures as known noise. `check.sh --runtime`: 50 passed.

## P4-016 — General Dashboard

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-003, P4-008, P4-010, P4-011, P4-015

**Description:**

General Dashboard (§21.1–21.4).

**Acceptance criteria:**

- [x] Opened from the right bar button, IPC and shortcut.
- [x] Clock, calendar, weather, performance, network, devices, workspaces and active window, from existing services.
- [x] Quick actions; unsupported ones are hidden.

**Validation:**

- Nested run on two outputs; screenshots; idle cost after closing.

**Evidence:**

- [x] Right bar button (`dashboard` widget, start of the right bar), IPC (`panels open dashboard <screen>`) and the global shortcut `mao-shell:dashboard` (F3 in the nested config). The user's bind is only proposed (`SUPER + ALT + D`, unbound; `SUPER + D` runs the user's wallpaper script) in `docs/HYPRLAND_INTEGRATION.md`.
- [x] Clock, date, calendar, weather, performance, network, connected devices (audio output and Bluetooth), workspaces and active window, all from existing services; a click on weather, performance, network or devices opens the existing dashboard as a subpanel (subpanel width 340 → 412 so they fit).
- [x] Quick actions: Do Not Disturb, only while mao-shell serves notifications; lock screen (Phase 5), screenshot (P4-022) and settings (P4-019) are hidden until they exist.
- Nested runs: main view, two subpanels and quick action reviewed in screenshots; a second output (`MAO-TEST-2`) gets the panel with its own workspaces, and removing it closes the panel.
- Idle cost: metrics consumers 1 (bar) before opening, 2 open, 3 with the performance subpanel, back to 1 after closing (`metrics snapshot` now reports `consumers`).
- Unit tests: `tst_dashboardLogic.qml`; `tst_lateralLogic.qml` updated for the wider subpanels. `check.sh`: 49 passed.
- Seen, not changed (P4-003 behaviour): `panels open <name> <unknown screen>` by IPC keeps the panel state on a monitor that does not exist, so nothing shows until it is closed.
- User check (2026-12-04): works well; everything they looked at is functional. `SUPER + ALT + D` added to the user's Hyprland binds at their request.

## P4-017 — Control Center

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-009, P4-010, P4-011, P4-016

**Description:**

Quick settings (§21.5–21.8).

**Acceptance criteria:**

- [x] Network, audio, Bluetooth and system blocks with subpanels, in the General Dashboard's panel.
- [x] Brightness and battery appear only with supported hardware.
- [x] System settings open installed applications, detected at runtime.

**Validation:**

- Nested run with fakes; keyboard-only walk through every block.

**Evidence:**

- [x] `modules/control-center/ControlView.qml` is the `control` view of the `dashboard` panel: sound (output and microphone level and mute), network (primary connection, Ethernet, Wi-Fi switch with Wi-Fi hardware, VPNs), Bluetooth (power switch, connected devices), screen and system blocks. A click on a block opens `audio`, `network` or `bluetooth` as a subpanel (device choice and management there).
- [x] `BrightnessService` (sysfs backlight, writes through logind `SetBrightness`, no root) and `PowerService` (UPower; low and critical alerts through `notify-send`, `power.*`). This desktop has neither, so both blocks are hidden in the real session; shown with `run-nested.sh --fake-power`.
- [x] `ApplicationService.settingsApps`: desktop category `Settings`, detected at runtime (here: Qt6 settings, nm-connection-editor, pavucontrol, Kvantum Manager, uuctl); a click launches it and closes the panel.
- Integration: `tests/integration/power-service.sh` (fake UPower, logind, sysfs and notify-send): 37 checks passed, among them alerts once per level and re-armed by charging, `power.alerts` off, brightness never 0, outside changes followed only while watched, a logind refusal reported and read back.
- Unit tests: `tst_brightnessLogic.qml`, `tst_powerLogic.qml`, `tst_controlLogic.qml`, `tst_applicationLogic.qml` (settings apps). `check.sh`: 51 passed.
- Nested run with `--fake-power`: screenshots of the view reviewed (42 % with time left, 4 % critical in red with the notification card); Tab walks the blocks, buttons and sliders with a visible focus ring; brightness written to the fake sysfs. `--check` with `--fake-power` alone and with `--fake-network --fake-bluetooth`: passed; with every fake together (`--fake-media --fake-network --fake-bluetooth --fake-power`) it passed after fixing `run-nested.sh`: `--fake-media` combined with a fake system bus failed to start (`env: -u`), because the removed variable sat between prepended assignments. Removals are now kept apart (`qs_unset`).
- Not done: arrow keys on the sliders were not pressed in that run, because without `--fake-media` they act on the user's real audio. The two-output check was not repeated for this view (same panel as P4-016).
- User check (2026-12-04): looks good. Weather did not load without `--fake-weather`: expected, nested runs send it to a closed port unless `--fake-weather` or `--real-weather` is given.

## P4-018 — Wallpaper Selector

- **Status:** VALIDATION
- **Priority:** MEDIUM
- **Dependencies:** P4-003

**Description:**

Wallpaper service and selector (§20).

**Acceptance criteria:**

- [x] Wallpapers are applied with `awww` and the Wallust script, without touching rEFInd or SDDM (see Pending decisions).
- [x] Recursive scan of one configurable root, with search and hover preview; invalid images are skipped.
- [x] Persistent thumbnails, refreshed when the original changes; generation is bounded and asynchronous, checked with about 1,900 images.
- [x] One click applies to all monitors and the palette follows.

**Validation:**

- Integration test with a temporary directory and a fake apply command; the user's wallpaper changes only with agreement.

**Evidence:**

- [x] `services/wallpaper/` (`WallpaperService.qml`, `wallpaperLogic.js`), `modules/wallpaper/` (`Wallpapers.qml`, `WallpaperView.qml`, `WallpaperCell.qml`), module `wallpaper` in the registry, global shortcut `mao-shell:wallpapers`, launcher action, settings section `wallpaper` (`wallpaper.directory`, `wallpaper.paletteScript`, `wallpaper.pathFile`; defaults `~/Pictures/Wallpapers`, empty, empty), translations (en, es).
- Unit tests: `tst_wallpaperLogic.qml` (7: paths, scan parsing with links, duplicates, hostile names and thumbnails, stale files, batches, search with accents, `awww query`, script arguments); catalogue and launcher action tests updated.
- Integration: `wallpaper-service.sh` on a temporary folder with a fake awww and a fake palette script: recursive scan with a link to an image listed once, a broken image left out and not retried, thumbnails kept (0600), a changed image regenerated and a removed one's thumbnail deleted, `awww img` with the path as one argument and no `-o`, the path file written and read by the script, the theme follows the new palette, a `$(touch PWNED)` file name applied as data, missing and unset folders, no awww. `check.sh`: 63 passed.
- User check (2026-12-06): the selector should close after applying, and in the nested run the colours did not change (the stand-in colour script only recorded the path). Now: the selector closes once awww shows the chosen image (signal `wallpaperSet`) and stays open with the error otherwise; `run-nested.sh` runs Wallust with the user's settings but only the mao-shell template and a private cache into a palette of the nested shell's own (`MAO_SHELL_THEME_PALETTE`, new ThemeService override). Verified: an image applied over IPC in the nested run, its palette written (6 s with the user's kmeans backend), `theme status` ready (palette: wallust) with tokens rebuilt; the user's `~/.cache/mao-shell/wallust.json` unchanged (same md5). `check.sh`: 63 passed.
- User request (2026-12-06): a "Random" entry, always first, that can give any image. Done: first cell with the shuffle icon (new icon `shuffle`) and its own preview, any image shown (all, or the search matches) but the current one; selection starts on it, a search moves it to the first match; IPC `wallpaper random <query>`. Unit test `test_pickRandom`; `wallpaper-service.sh` checks random among matches, no match, and never the current one. Nested run: the Random cell first with its preview (screenshot). `check.sh`: 63 passed.
- About 1,900 images (the user's folder read only, thumbnails in a temporary cache): 1,891 images, scan 0.34 s, all thumbnails in about 95 s in the background (two workers, nice 10), 33 MB, shell RSS about 155 MB; a second scan with everything cached 0.36 s.
- Nested run (`run-nested.sh --temp-config`, F4): folder set over IPC, grid, search and the larger preview on screen; an animated GIF applied with the nested session's own awww-daemon; the stand-in colour script got the path; the user's awww cache and wallpaper unchanged.
- Not done: the real colour script (the user's `wallust_colors.sh` restarts Waybar and needs `pathFile` = `~/.config/hypr/scripts/.current_wallpaper_path`) runs only at the production switch, after showing the exact steps. The blurred Rofi copy, rEFInd and SDDM steps of the user's Rofi script are not done (decided 2026-12-02).
- User check (2026-12-06): works. Pending before closing, at the user's request: the Random entry should show (preview) the image it will apply; some design changes the user will describe.

## P4-019 — Settings Window

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-003

**Description:**

The settings window (§34.2, §34.4) and its first sections. Decided 2026-12-04: a normal Hyprland window (`FloatingWindow`) in `modules/settings/`, with a section list on the left and the section on the right. Other sections are P4-026 to P4-029.

**Acceptance criteria:**

- [x] One window, opened from the Launcher search, the Control Center, a global shortcut and IPC (`settings open [section]`); opening it again focuses the same window.
- [x] Section list with keyboard navigation and a search over the settings.
- [x] Sections: language, accessibility, weather and system integration (battery alerts).
- [x] Every change is validated and saved by `ConfigService` at once (no save button); invalid input is explained and not saved.

**Validation:**

- Headless test of each setting (value saved, invalid value refused); persistence across restart; keyboard check in a nested run.

**Evidence:**

- [x] `modules/settings/` (`Settings.qml` with a `FloatingWindow`, `SettingsView.qml`, `SettingField.qml`) and `SettingsService` with the catalogue in `settingsLogic.js`. Entries: Launcher results, the dashboard's quick action (now shown), a button in the Control Center's system block, the shortcut `mao-shell:settings`, IPC `settings open <section>`.
- Integration: `tests/integration/settings-service.sh`: every setting saved, every kind of invalid value refused with its key, file contents checked, search in both languages and on option texts, values kept across a restart.
- Unit tests: `tst_settingsLogic.qml` (7). `check.sh`: 53 passed. `run-nested.sh --check` passed.
- Nested run: the window tiles as a normal window; opened on a section by IPC; closed from Hyprland, which closes it in the service; opening it again keeps one window. In the Launcher, "bater" listed the three battery settings and Enter opened the system section with the focus on the field. Typing 60 showed "out of range" and kept 20; 20 was saved. Screenshots reviewed.
- Not verified: raising an open window that is behind another window (only one window existed in the nested session).
- User check (2026-12-04): works well.

## P4-026 — Notification Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-013, P4-019

**Description:**

Settings section for notifications (§22.7, P4-013).

**Acceptance criteria:**

- [x] Cards (popups, maximum shown), Do Not Disturb schedule, critical exception and application exceptions.
- [x] Rules by application (kind and importance), listing the applications seen in the history.

**Validation:**

- Headless test of each setting; nested check of the section.

**Evidence:**

- [x] Section `notifications` in `settingsLogic.SECTIONS`: `popups`, `maxCards` (1–6), `dnd.scheduled`, `dnd.from`/`dnd.to` (kind `time`), `dnd.allowCritical`, `dnd.exceptions` (kind `apps`, one switch per application) and `rules` (kind `rules`, importance and kind per application, "Automatic" removes it).
- Integration: `settings-service.sh` now also saves every notification setting and refuses a bad time, an empty application and an invalid rule; the file holds exactly the valid values.
- Unit tests: `tst_settingsLogic.qml` (10), including list objects from typed QML arguments, which the first nested run showed were refused as arrays. `check.sh`: 53 passed.
- Nested run with three test notifications (Steam, Thunderbird, Signal) on the private bus: the section lists the three applications; an exception and two rules set over IPC show as the selected switch and buttons; the switches line up with the others. Screenshots reviewed.
- Not verified on screen: clicking the rule buttons (same `apply` path as IPC, covered by the tests).
- User check (2026-12-04): likes the approach; three test notifications sent to the private bus of the user's nested session.

## P4-027 — Icon Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-002, P4-019

**Description:**

Settings section for icons: replaced icons and return to the base ones (`IconService`, P4-002).

**Acceptance criteria:**

- [x] Every icon with its current look; replace it with a file and return to the base one.
- [x] Invalid files are refused with an explanation.

**Validation:**

- Headless test with temporary icon files; nested check.

**Evidence:**

- [x] Section `icons` (`icons.custom`, and `icons.base` edited by `modules/settings/IconEditor.qml`): a grid of every icon, a dot on those using the user's file; the chosen one shows its state, "Use the base icon"/"Use my file" and a path field to replace it.
- [x] `IconService.importFile(name, path)`: absolute or `~/` path to an `.svg`, read, checked with `problem()` and only then written to `$XDG_CONFIG_HOME/mao-shell/icons/<name>.svg`; `importState` and IPC `icons importFile`/`importState`.
- Unit tests: `tst_iconOverrideLogic.qml` (7, with `importPath` and `problemKey`), `tst_settingsLogic.qml` (11). `check.sh`: 53 passed.
- Nested run (`--temp-config`, so the copy went to the temporary config): a star SVG replaced `volume` (shown in the grid and in the bar); an SVG with a script was refused with `settings.icons.error.script`. Screenshot reviewed.
- Not verified on screen: typing a path and pressing Replace (same `importFile` call as IPC).
- User check (2026-12-04): reviewed in the nested session; everything seen works.

## P4-028 — Bar and Widget Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-004, P4-019

**Description:**

Settings section for the bars and their widgets (§8, §9).

**Acceptance criteria:**

- [x] Each bar's visibility; widgets added, removed and moved between sections; widget options that exist.
- [x] Changes apply live and survive a restart.

**Validation:**

- Headless test of the bar configuration; nested check on two outputs.

**Evidence:**

- [x] Section `bars` in `settingsLogic.SECTIONS`: `bars.<edge>.visibility` (choice) and `bars.<edge>.widgets` (kind `widgets`, edited by `modules/settings/WidgetEditor.qml`): widgets by section with up/down (crossing into the next section), show, remove, options from the registry, move to another bar that fits, and add any type that fits.
- [x] The widget registry moved from `modules/bar/widgetLogic.js` to `core/widgetRegistry.js` (services never depend on modules), with `limits` for the options. Editing steps and the check in `services/config/barSettingsLogic.js`; `SettingsService.editWidget` and IPC `settings editWidget <edge> <op> <id> <json>`.
- Unit tests: `tst_barSettingsLogic.qml` (7), `tst_settingsLogic.qml`, `tests/core/tst_widgetRegistry.qml`. Integration: `settings-service.sh` adds, moves, hides, sets an option, moves to another bar and removes over IPC, refuses a wrong bar, an out-of-range option, a duplicate id and an unknown type, checks the file and the values after a restart. `check.sh`: 53 passed.
- Nested run with a second (headless) output: the section renders; moving the clock to the left bar with seconds and hiding the bottom bar showed at once on the second monitor. Screenshots reviewed.
- Not verified on screen: the option rows and "Move to" buttons of a chosen widget (same `editWidget` path as IPC, covered by the tests).
- User check (2026-12-04): everything works as it should.

## P4-029 — Shortcut Settings

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-019

**Description:**

Read-only list of mao-shell's global shortcuts and the user's Hyprland binds, with conflicts (§29).

**Acceptance criteria:**

- [x] Each mao-shell shortcut with the key bound to it in Hyprland, or none.
- [x] Conflicts shown; nothing is written to the Hyprland configuration.

**Validation:**

- Headless test with a fake bind list; nested check.

**Evidence:**

- [x] `services/hyprland/BindService.qml` (logic in `shortcutLogic.js`: `parseBinds`, `scanLua`, `conflicts`, `overview`) and section `shortcuts` (`modules/settings/ShortcutList.qml`): each shortcut with its keys and state, how to write a bind, the keys used twice and every Hyprland bind on request. With Hyprland 0.57's Lua configuration the live binds do not name their target, so the keys are read from the configuration files and confirmed against the live binds.
- Unit tests: `tst_bindReview.qml` (5, fake bind list and fake Lua files), `tst_settingsLogic.qml`. Integration: `bind-service.sh` with a fake `hyprctl`: Lua files through `require`, bound/conflict/inactive/unbound, a missing required file, a conf bind list, unreadable output and no `hyprctl`; the configuration files are unchanged. `check.sh`: 55 passed.
- Nested run: the section lists the nested binds (SUPER + C, SUPER + SPACE and F1, F2, F3, SUPER + ESCAPE; Settings without keys); a `hyprctl reload` of the nested Hyprland read the binds again. Screenshot reviewed.
- Read-only check of the real configuration (headless shell, real `hyprctl binds -j` output saved to a file): 10 files read, `SUPER + ALT + D` found for the dashboard and active, no conflicts among 57 binds.
- Not done: changing shortcuts from the window (§29.2); this task is read only.
- User check (2026-12-04): works well.

## P4-020 — Desktop Edit Mode

- **Status:** PENDING
- **Priority:** MEDIUM
- **Dependencies:** P4-003, P4-019

**Description:**

Visual widget editing (§6.3).

**Acceptance criteria:**

- [ ] Entering and leaving is explicit; controls appear only in this mode.
- [ ] Add, remove, enable, reorder, resize within limits and move widgets between bars, with drag-and-drop and a keyboard alternative.
- [ ] Bars can be shown or hidden; widget settings are reachable.
- [ ] Changes persist through the configuration service; an incompatible drop is refused.

**Validation:**

- Unit tests of the list operations; nested run on two outputs; manual drag check by the user.

**Evidence:** —

## P4-021 — Layout Profiles

- **Status:** PENDING
- **Priority:** LOW
- **Dependencies:** P4-020

**Description:**

Saved widget distributions (§6.4).

**Acceptance criteria:**

- [ ] Save, rename, duplicate, delete, switch and restore the default.
- [ ] Names are validated; an invalid profile is never applied; deleting asks for confirmation.

**Validation:**

- Unit and headless integration tests, including corrupt profiles.

**Evidence:** —

## P4-022 — Screenshot Integration

- **Status:** PENDING
- **Priority:** LOW
- **Dependencies:** P4-016, P4-019

**Description:**

flameshot from the dashboard and a shortcut (§24).

**Acceptance criteria:**

- [ ] Dashboard action, configurable destination folder and open-folder shortcut.
- [ ] Hidden when flameshot is missing; the user's flameshot configuration is not modified.

**Validation:**

- Integration test with a fake flameshot; manual check by the user.

**Evidence:** —

## P4-024 — Clipboard History

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-003, P4-019

**Description:**

Clipboard interface on the installed cliphist (§26). Added 2026-12-02 (user decision).

**Decisions (user, 2026-12-05):** mao-shell runs its own watchers (pause, limit, password copies skipped); the user's two autostart watchers are removed only at the production switch, with authorization, and until then mao-shell starts none where they record. The launcher shows the history only with the prefix `v `.

**Acceptance criteria:**

- [x] Text and images with preview and search; copy again, delete one, clear with confirmation; available in launcher search.
- [x] Configurable limit and pause, as far as cliphist allows; the existing `wl-paste` watchers are not duplicated or changed without authorization.
- [x] Contents are never logged and are passed through standard input, not command lines.
- [x] Without cliphist the section is unavailable.

**Validation:**

- Integration test with a temporary cliphist database; the user's history is never read or changed by a test.

**Evidence:**

- [x] `services/clipboard/` (`ClipboardService.qml`, `clipboardLogic.js`), launcher mode `v ` with preview, quick actions (open, pause/resume, clear), settings section `clipboard` (`clipboard.recording`, `clipboard.maxItems`), defaults in `config/defaults.json`.
- Unit tests: `tst_clipboardLogic.qml` (6: list parsing with images and hostile text, filter, ids, limits, scripts take arguments), `tst_launcherActions.qml` (clipboard actions; none to pause while the user's own watchers record).
- Integration: `clipboard-service.sh` with the real cliphist on a temporary database and fake wl-copy: listing, text and image preview (0600 file), copy again with the exact contents (including `$(touch PWNED)`, nothing run), unknown and hostile ids refused, delete one, clear refused without a confirmation, no contents in the log, unavailable without cliphist. `check.sh`: 61 passed.
- Nested run (temporary database; the user's watchers on their own display untouched): copies made in the nested display were stored, one copied with `wl-copy --sensitive` was not; pausing stopped the watchers and a copy made meanwhile was not stored, not even when recording resumed (the first run stored it: fixed by skipping each watcher's first call).
- Not verified by me: the `v ` view on screen, accepting the clear confirmation (needs a click), a real password manager copy.
- Incident: while checking that nothing had leaked, one command counted matching lines in the user's real history (`cliphist list | grep -c`); only a number was printed, no contents. Reported to the user.
- User check (2026-12-05): launcher `v ` view with text and image previews, search, copy again, delete, clear with confirmation, pause and limit in Settings: everything works as described.

## P4-025 — Files and Trash

- **Status:** PENDING
- **Priority:** LOW
- **Dependencies:** P4-016

**Description:**

Files section in the dashboard (§25). Added 2026-12-02 (user decision).

**Acceptance criteria:**

- [ ] Recent files when a reliable source exists; open a file, its location and the default file manager.
- [ ] Trash list and restore following the freedesktop trash specification; permanent deletion needs confirmation and never leaves the trash directory.
- [ ] File names are data and are not logged.

**Validation:**

- Integration test on a temporary home and trash; the user's trash is never changed.

**Evidence:** —

## P4-023 — Phase 4 Review and Completion

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** P4-001 to P4-022, P4-024 to P4-029

**Description:**

Verify the ROADMAP Phase 4 completion criteria and record the phase as complete.

**Acceptance criteria:**

- [ ] All P4 tasks are completed with evidence.
- [ ] ROADMAP Phase 4 completion criteria are verified one by one.
- [ ] `check.sh --runtime` passes on a clean tree.
- [ ] Phase 5 prerequisites are confirmed.

**Validation:**

- Clean validation run and review of all P4 evidence.

**Evidence:** —

---

# 12. Future Phase Planning

Future phases are intentionally not broken down into implementation tasks.

Their planning status will be updated when the project is ready to begin them.

| Phase | Name | Planning status |
|---|---|---|
| P5 | Visual Refinement | NOT PLANNED |
| P6 | mao Assistant | NOT PLANNED |
| P7 | Reliability and Optimization | NOT PLANNED |
| P8 | Installation and Release | NOT PLANNED |

Before starting a future phase:

1. Review its objectives in `ROADMAP.md`.
2. Inspect the current implementation.
3. Identify dependencies and architectural constraints.
4. Define detailed tasks and acceptance criteria.
5. Identify relevant validation procedures.
6. Update this document before implementation begins.

---

# 13. Task Lifecycle and Agent Responsibilities

The development agent must maintain this document as work progresses.

### Before starting a task

- Confirm that its dependencies are satisfied.
- Review relevant project documentation.
- Inspect the current implementation.
- Confirm that its scope and acceptance criteria are clear.
- Mark the task `IN_PROGRESS`.

### During implementation

- Keep changes focused on the task.
- Avoid unrelated refactoring.
- Record relevant technical decisions.
- Identify blockers as soon as they appear.
- Do not silently expand the task scope.

### After implementation

- Mark the task `VALIDATION`.
- Execute the required validation procedures.
- Resolve identified issues or document blockers.
- Record relevant evidence.
- Update related documentation.

### On completion

- Verify all acceptance criteria.
- Mark the task `COMPLETED`.
- Update phase progress.
- Update `CHANGELOG.md` when the changes warrant a project history entry.
- Keep the roadmap and task tracking consistent.

### When blocked

- Mark the task `BLOCKED`.
- Explain the blocking condition.
- Identify the required decision, dependency or corrective action.
- Do not claim completion while the blocker remains unresolved.

## 13. Progress Reporting

At meaningful checkpoints, provide a concise progress report containing:

- Active phase.
- Current task.
- Completed tasks.
- Pending tasks.
- Blocked tasks.
- Validation results.
- Relevant risks.
- Recommended next task.

Progress reports must reflect repository evidence rather than assumptions.

## 14. Change Management

Tasks may be added, modified, split, merged or cancelled when implementation experience justifies it.

Changes must:

- Preserve stable task identifiers where possible.
- Document relevant scope changes.
- Maintain dependency consistency.
- Update phase progress.
- Remain consistent with `ROADMAP.md`.
- Respect approval requirements in `AGENTS.md`.

A cancelled task must remain identifiable in project history rather than having its identifier silently reused.

## 15. Definition of Done

A task is complete only when:

1. Its implementation satisfies the stated objective.
2. All applicable acceptance criteria pass.
3. Required validation has been performed.
4. No unresolved critical issue remains within its scope.
5. Relevant documentation has been updated.
6. The task status and evidence are recorded.

A phase is complete only when all required tasks and the corresponding milestone criteria in `ROADMAP.md` are satisfied.

---

## 16. Guiding Principle

**Plan the next phase in detail, execute in small verifiable steps, and keep the project state synchronized with reality.**

This task tracker is the operational source of truth for mao-shell development.