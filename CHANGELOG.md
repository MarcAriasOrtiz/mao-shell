# Changelog

Only implemented, meaningful changes are recorded here, newest first.

## Unreleased

- Shell bootstrap: feature modules load through `core/ModuleLoader.qml`. A broken module is logged and isolated instead of stopping the shell, and module root files hot-reload. Logging uses Qt categories (`mao.*`), with debug output in development runs.
- Unit tests: `tests/` with Qt 6 `qmltestrunner`, run by `scripts/check.sh`.
- Milestone: Phase 0 (Project Foundation) completed. The entry point loads, validation is repeatable, and the structure and conventions are documented.
- Validation tooling: `scripts/check.sh` (Qt 6 qmllint, `bash -n`, ShellCheck, optional runtime check) and `scripts/run-nested.sh` (runs the shell in a nested Hyprland isolated from the user's session). Procedure in `docs/validation/VALIDATION_STRATEGY.md`.
- Specification decisions: mao-shell replaces dunst as notification server, and the lock screen is built with Quickshell `WlSessionLock` and PAM instead of hyprlock.
- Minimal Quickshell entry point (`shell.qml`) and development conventions (`DESIGN_PATTERNS.md` §21).
- Agent documentation moved to `ai_docs/` (skills now in `ai_docs/skills/`); added `CLAUDE.md` and `.claude/skills` symlink for Claude Code.
- Initial project documentation, OpenCode configuration and project skills.
