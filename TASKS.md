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
| P1 | Core Architecture | NOT PLANNED | — |
| P2 | Shell Foundation | NOT PLANNED | — |
| P3 | System Integrations | NOT PLANNED | — |
| P4 | Core User Experience | NOT PLANNED | — |
| P5 | Visual Refinement | NOT PLANNED | — |
| P6 | Reliability and Optimization | NOT PLANNED | — |
| P7 | Installation and Release | NOT PLANNED | — |

Progress percentages must reflect completed tasks in the relevant phase, not estimated effort or elapsed time.

A phase must not be treated as complete until its milestone requirements in `ROADMAP.md` have been satisfied.

---

# 7. Active Phase — P0: Project Foundation

**Objective:** Establish a reproducible, organized and validated foundation for mao-shell development.

**Phase status:** COMPLETED (2026-11-30). Next: plan Phase 1 in detail before implementation (§8).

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

# 8. Future Phase Planning

Future phases are intentionally not broken down into implementation tasks.

Their planning status will be updated when the project is ready to begin them.

| Phase | Name | Planning status |
|---|---|---|
| P1 | Core Architecture | NOT PLANNED |
| P2 | Shell Foundation | NOT PLANNED |
| P3 | System Integrations | NOT PLANNED |
| P4 | Core User Experience | NOT PLANNED |
| P5 | Visual Refinement | NOT PLANNED |
| P6 | Reliability and Optimization | NOT PLANNED |
| P7 | Installation and Release | NOT PLANNED |

Before starting a future phase:

1. Review its objectives in `ROADMAP.md`.
2. Inspect the current implementation.
3. Identify dependencies and architectural constraints.
4. Define detailed tasks and acceptance criteria.
5. Identify relevant validation procedures.
6. Update this document before implementation begins.

---

# 9. Task Lifecycle and Agent Responsibilities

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

## 10. Progress Reporting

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

## 11. Change Management

Tasks may be added, modified, split, merged or cancelled when implementation experience justifies it.

Changes must:

- Preserve stable task identifiers where possible.
- Document relevant scope changes.
- Maintain dependency consistency.
- Update phase progress.
- Remain consistent with `ROADMAP.md`.
- Respect approval requirements in `AGENTS.md`.

A cancelled task must remain identifiable in project history rather than having its identifier silently reused.

## 12. Definition of Done

A task is complete only when:

1. Its implementation satisfies the stated objective.
2. All applicable acceptance criteria pass.
3. Required validation has been performed.
4. No unresolved critical issue remains within its scope.
5. Relevant documentation has been updated.
6. The task status and evidence are recorded.

A phase is complete only when all required tasks and the corresponding milestone criteria in `ROADMAP.md` are satisfied.

---

## 13. Guiding Principle

**Plan the next phase in detail, execute in small verifiable steps, and keep the project state synchronized with reality.**

This task tracker is the operational source of truth for mao-shell development.