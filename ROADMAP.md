# mao-shell — Development Roadmap

> A progressive development roadmap for mao-shell, a modular desktop shell built with Quickshell, QML and JavaScript for Arch Linux, Wayland and Hyprland.

## 1. Purpose

This document defines the long-term development direction of mao-shell.

It establishes the project's major development phases, their objectives, dependencies and completion criteria without prematurely defining every implementation task.

mao-shell follows a **progressive planning strategy**:

- All major development phases are defined in advance.
- Detailed tasks are created immediately before each phase begins.
- Future phases may be refined as technical knowledge and implementation experience evolve.
- Completed milestones must be validated before the project advances.
- Changes to scope and architecture must remain consistent with the project's specifications and design principles.

This roadmap is a living document and must be updated as the project evolves.

## 2. Project Direction

mao-shell aims to become a distinctive, reliable and highly customizable desktop shell for Arch Linux environments using Wayland and Hyprland.

Its development is guided by the following principles:

- Modular and maintainable architecture.
- Native Quickshell, QML and JavaScript implementation.
- First-class multi-monitor support.
- Responsive and accessible user interfaces.
- Consistent visual identity and customizable appearance.
- Reliable system integrations with graceful degradation.
- Low resource consumption and efficient rendering.
- Safe interaction with the host system.
- Progressive implementation supported by continuous validation.

The project must remain usable and maintainable throughout development.

## 3. Development Strategy

Development is organized into major phases.

Each phase follows the same lifecycle:

1. **Phase preparation:** Review the roadmap, specifications, design patterns and relevant skills.
2. **Task definition:** Create a detailed task breakdown with dependencies and acceptance criteria.
3. **Implementation:** Develop small, independently testable units.
4. **Validation:** Execute the appropriate static, automated, integration and runtime checks.
5. **Documentation:** Update technical documentation and implementation records.
6. **Phase review:** Evaluate completion criteria and identify outstanding risks.
7. **Progression:** Approve the next phase when its prerequisites are satisfied.

A phase must not be considered complete merely because its planned code has been written.

## 4. Development Phases

### Phase 0 — Project Foundation

**Status:** COMPLETED (2026-11-30). Evidence in `TASKS.md` P0-007.

**Objective:** Establish a reproducible and well-organized development environment and repository foundation.

Scope:

- Initialize and organize the project repository.
- Establish the initial directory structure.
- Configure the Quickshell entry point.
- Define project-level development conventions.
- Verify the installed Quickshell and Qt environment.
- Establish basic development and validation commands.
- Configure version control and repository hygiene.
- Verify that the initial shell can be launched and stopped safely.

Expected outcome:

A minimal, reproducible Quickshell project that serves as the foundation for further development.

Completion criteria:

- Project structure is established and documented.
- The entry point loads successfully.
- The development environment is verified.
- Basic validation procedures are available.
- No unintended modifications to the user's desktop configuration are introduced.

### Phase 1 — Core Architecture

**Status:** COMPLETED (2026-12-01). Evidence in `TASKS.md` P1-008.

**Objective:** Build the architectural foundation that all subsequent shell features will depend on.

Scope:

- Define the application bootstrap and lifecycle.
- Establish shared services and service ownership.
- Implement centralized configuration management.
- Establish the semantic design token system.
- Integrate Wallust as the primary color source, with fallback behavior.
- Define theme and visual profile infrastructure.
- Establish reusable core UI primitives.
- Implement multi-monitor discovery and lifecycle management.
- Define error handling and logging conventions.

Expected outcome:

A functional core architecture capable of supporting independent shell features without unnecessary coupling.

Completion criteria:

- Shared services have clear responsibilities.
- Configuration and theme systems are centralized.
- UI components consume consistent semantic tokens.
- Monitor discovery and lifecycle handling work reliably.
- The architecture supports incremental feature development.
- Critical architectural decisions are documented.

### Phase 2 — Shell Foundation

**Status:** COMPLETED (2026-12-01). Evidence in `TASKS.md` P2-009.

**Objective:** Implement the primary desktop shell surfaces and interaction infrastructure.

Scope:

- Main panel and bar infrastructure.
- Widget framework: widgets assignable to any bar, ordering and persistence (`COMPONENT_SPECS.md` §6.1–6.2).
- Reusable popup and overlay systems.
- Surface positioning and sizing.
- Monitor-specific surface management.
- Navigation and interaction foundations.
- Keyboard and focus management.
- Surface visibility and lifecycle control.
- Responsive layouts and scaling behavior.

Expected outcome:

A stable shell foundation with functional surfaces and reusable interaction patterns.

Completion criteria:

- Main shell surfaces render correctly.
- Surface lifecycle and visibility behave predictably.
- Multiple monitors are supported.
- Keyboard interaction and focus behavior are functional.
- Normal desktop windows remain managed by Hyprland.
- Shell surfaces do not interfere with ordinary window management.

### Phase 3 — System Integrations

**Status:** COMPLETED (2026-12-02). Evidence in `TASKS.md` P3-011.

**Objective:** Establish reliable communication between mao-shell and the host desktop environment.

Scope:

- Hyprland integration.
- CPU, memory and GPU monitoring.
- Audio integration through PipeWire.
- Media controls through MPRIS.
- Network management integration.
- Bluetooth integration.
- Notification server (replacing dunst, with authorization).
- System update checks for official repositories and AUR (`COMPONENT_SPECS.md` §17).
- Hardware discovery and hotplug handling.
- Capability detection and fallback mechanisms.

Expected outcome:

A set of reusable, independently managed services that expose reliable system state to the UI.

Completion criteria:

- Supported integrations operate correctly in the detected environment.
- Missing dependencies are handled gracefully.
- External processes execute asynchronously.
- Failures in one integration do not destabilize unrelated services.
- Resource usage remains controlled.
- Host-system modifications require explicit authorization.

### Phase 4 — Core User Experience

**Status:** COMPLETED (2026-12-06). Evidence in `TASKS.md` P4-023.

**Objective:** Deliver the main user-facing functionality of mao-shell.

Scope:

- Application launcher.
- Quick settings and system controls.
- Dashboard infrastructure.
- Wallpaper management.
- System status interfaces.
- Media and audio controls.
- Network and Bluetooth controls.
- User-facing shell configuration.
- Desktop Edit Mode and layout profiles (`COMPONENT_SPECS.md` §6.3–6.4).
- Integration of the previously implemented system services.
- Notifications interface and Do Not Disturb, system tray, and power menu.
- Clock dashboard with calendar and weather.
- Clipboard history, files and trash, and screenshot integration.
- Spanish and English localization.

Expected outcome:

A coherent and usable desktop shell experience built on the established architecture.

Completion criteria:

- Core interactions work end to end.
- UI state remains synchronized with actual system state.
- User actions provide appropriate feedback.
- Errors and unavailable capabilities are communicated clearly.
- Core features remain functional across supported monitor configurations.

### Phase 5 — Visual Refinement and Customization

**Status:** COMPLETED (2026-12-24). Released as `v0.5.0`. Evidence in `TASKS.md` P5-021.

**Objective:** Develop the visual identity and customization capabilities of mao-shell.

Scope:

- Minimal, Glass, Balanced and Compact visual profiles.
- Custom profile support.
- Custom saved palettes (`COMPONENT_SPECS.md` §8.3).
- Per-application window effects through Hyprland rules (`COMPONENT_SPECS.md` §8.5).
- Typography and spacing refinement.
- Animations everywhere, above all in the bars, and a hover bulge of the bars (user request, 2026-12-06; `COMPONENT_SPECS.md` §5.4).
- New bar widgets: power menu, weather, quick utilities, open applications and a quick application menu (user request, 2026-12-06; `COMPONENT_SPECS.md` §9).
- A design pass over each section of the shell (user request, 2026-12-06): the visual changes the user leaves for later during the Phase 4 checks are collected in `TASKS.md` (§12, design notes) and done here, one section at a time, before `v1.0.0`.
- Surface materials, transparency and blur.
- Consistent component styling.
- Animation and transition refinement.
- Responsive layout improvements.
- Accessibility and reduced-motion behavior.
- High-contrast and scaling options.
- Audio visualizer on both sides of the media player in the bottom bar (`COMPONENT_SPECS.md` §12).
- Lock screen (`COMPONENT_SPECS.md` §30).
- Activity profiles and automations (`COMPONENT_SPECS.md` §28).
- Custom launcher actions (`COMPONENT_SPECS.md` §19.9).
- Usage statistics (`COMPONENT_SPECS.md` §33).

Expected outcome:

A visually cohesive, distinctive and customizable shell experience.

Completion criteria:

- Visual profiles are consistent across shell components.
- Every section has had its design pass, with the user's check.
- Theme changes propagate correctly.
- Components remain usable at supported scaling levels.
- Reduced-motion and accessibility settings are respected.
- Visual effects do not introduce unnecessary performance overhead.
- Customization does not compromise architectural consistency.

### Phase 6 — mao Assistant

**Objective:** Deliver the mao Assistant (`COMPONENT_SPECS.md` §27). Added 2026-12-02 (user decision).

Scope:

- Assistant interface and conversation features.
- Backend connection, authentication and transport, decided when the phase is planned.
- Voice input and output, as far as the chosen backend and transcription allow.
- Distinction between proposed, authorized and executed actions (`AGENTS.md` §13).
- Passwords in the shell, with KeePassXC as the engine (user decision, 2026-12-30; `TASKS.md` P6-009).

Expected outcome:

A usable assistant integrated with the shell, replaceable at the backend.

Completion criteria:

- The assistant works end to end with the chosen backend.
- Credentials and conversations are handled safely and never logged.
- Without a backend the assistant is unavailable and the rest of the shell is unaffected.
- No action is executed without the required authorization.

### Phase 7 — Reliability, Compatibility and Optimization

**Objective:** Improve stability, performance and operational reliability before distribution.

Scope:

- Regression testing.
- Runtime and integration testing.
- Multi-monitor and hotplug testing.
- Long-running stability and soak testing.
- CPU, memory and GPU profiling.
- Idle and active performance measurements.
- Error recovery and service restart behavior.
- Configuration persistence and migration testing.
- Security review.
- Accessibility verification.
- Compatibility testing against relevant Arch Linux environments.
- System health and diagnostics (`COMPONENT_SPECS.md` §32).
- Disk cleanup (`COMPONENT_SPECS.md` §42), started before the phase (P7-001, user decision 2026-12-28).

Expected outcome:

A thoroughly validated shell suitable for regular daily use.

Completion criteria:

- Critical functionality passes its validation requirements.
- No known unresolved critical security or stability issues remain.
- Resource consumption is measured and reviewed.
- Recovery mechanisms behave predictably.
- Configuration changes and migrations are tested.
- Regression coverage protects established functionality.
- Validation evidence is recorded.

### Phase 8 — Installation, Maintenance and Release

**Objective:** Prepare mao-shell for safe installation, maintenance and distribution.

Brought forward (user decision, 2026-12-24): user-local installation, update, rollback and uninstallation (`TASKS.md` P5-034), for daily use from `v0.5.0` on. The rest stays here.

Scope:

- User-local installation workflow.
- Installation prerequisites and capability detection.
- Backup and rollback mechanisms.
- Update and upgrade workflow, including the 24-hour mao-shell version check (`COMPONENT_SPECS.md` §35.8).
- Configuration preservation.
- Installation diagnostics.
- Uninstallation workflow.
- Release packaging and versioning.
- User and developer documentation.
- README and contribution guidelines.
- Initial release preparation.

Expected outcome:

A documented and maintainable release that users can install, operate, update and remove safely.

Completion criteria:

- Installation is reproducible.
- Existing user configuration is preserved.
- Update and rollback procedures are validated.
- Uninstallation does not leave unintended modifications.
- Release documentation reflects actual implementation.
- Known limitations are documented.
- Release validation requirements are satisfied.

## 5. Phase Dependencies

The expected development sequence is:

```text
Phase 0: Project Foundation
        |
        v
Phase 1: Core Architecture
        |
        v
Phase 2: Shell Foundation
        |
        v
Phase 3: System Integrations
        |
        v
Phase 4: Core User Experience
        |
        v
Phase 5: Visual Refinement
        |
        v
Phase 6: mao Assistant
        |
        v
Phase 7: Reliability and Optimization
        |
        v
Phase 8: Installation and Release
```

This is the default progression, not an absolute restriction.

Some independent work may overlap when dependencies, architecture and validation requirements allow it. Such parallel development must not introduce unnecessary coupling or compromise the stability of shared foundations.

## 6. Progressive Task Planning

Detailed task planning must happen immediately before a phase begins.

For each phase, the agent must:

- Review the current repository state.
- Read relevant project specifications and design patterns.
- Identify applicable development skills.
- Inspect existing implementations before proposing changes.
- Identify dependencies and technical risks.
- Break the phase into small, independently testable tasks.
- Define acceptance criteria for each task.
- Identify required validation procedures.
- Estimate task complexity and implementation order.
- Record the resulting tasks in `TASKS.md`.

Future phases must not be expanded into speculative implementation tasks without a concrete reason.

The roadmap describes the intended direction. `TASKS.md` describes the actionable work.

## 7. Milestone Management

Each phase represents a major project milestone.

A milestone can be considered complete only when:

- Its required tasks are completed.
- Its acceptance criteria are satisfied.
- Relevant validation procedures pass.
- Outstanding issues are documented.
- Technical documentation is updated.
- No unresolved critical blocker prevents progression.

Milestone completion must be recorded in the project tracking documentation.

## 8. Scope and Priority Management

Development priorities must be evaluated according to:

1. Architectural dependencies.
2. Functional importance.
3. Security and reliability risks.
4. User experience impact.
5. Performance implications.
6. Implementation complexity.
7. Long-term maintenance cost.

New ideas and feature requests should be evaluated against the existing project specifications before being added to the roadmap.

Unplanned features must not silently expand the scope of an active phase.

If a change affects established architectural decisions or project-wide requirements, the agent must explain the implications and obtain approval when required by `AGENTS.md`.

## 9. Roadmap Maintenance

This document must be updated when:

- A milestone is completed.
- The development sequence changes.
- A major architectural dependency is discovered.
- Project scope changes.
- A phase is split, merged or redefined.
- A significant technical limitation affects the intended direction.

Completed phases should remain recorded as historical project milestones.

The roadmap must reflect the actual state of the project rather than an idealized or outdated plan.

## 10. Related Project Documentation

The roadmap must be used together with:

- `AGENTS.md` — Agent responsibilities, workflow and safety constraints.
- `COMPONENT_SPECS.md` — Functional product specifications.
- `DESIGN_PATTERNS.md` — Architecture and implementation conventions.
- `ai_docs/skills/` — Specialized technical development and validation guidance.
- `TASKS.md` — Current actionable development tasks.
- `CHANGELOG.md` — Implemented changes and project history.

## 11. Unphased Backlog

Features from `COMPONENT_SPECS.md` that are not yet assigned to a phase. Each item is assigned to a phase when that phase is planned.

- Global shortcut manager: editing shortcuts (Phase 4 only lists them). User decision 2026-12-19: planned once mao-shell runs in the user's real session, as a file of mao-shell's own included by their Hyprland configuration only with authorization.
- First-run setup assistant.
- (Done: SDDM in P5-036, rEFInd in P5-037.) rEFInd (boot menu) and SDDM (login screen) in keeping with mao-shell: a theme for each with its look (palette, typography, icons, composition), so that boot, login, lock screen and desktop belong together, and their background edited from the settings (background requested 2026-12-02, the whole look 2026-12-24). Both need root and a fault can leave the computer without a login or boot menu: designed and authorized separately, with a backup, a preview before applying and a way back.
- Several bar panels open at once, for example audio and media pinned together (suggested by the user 2026-12-02, to decide after daily use; today only one panel is open at a time).

## 12. Guiding Principle

**Build the foundation carefully, develop incrementally, validate continuously and evolve the roadmap based on real implementation experience.**

mao-shell should progress through verified capabilities, not simply through completed code or elapsed development time.