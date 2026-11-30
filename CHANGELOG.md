# Changelog

Only implemented, meaningful changes are recorded here, newest first.

## Unreleased

- Validation tooling: `scripts/check.sh` (Qt 6 qmllint, `bash -n`, ShellCheck, optional runtime check) and `scripts/run-nested.sh` (runs the shell in a nested Hyprland isolated from the user's session). Procedure in `docs/validation/VALIDATION_STRATEGY.md`.
- Specification decisions: mao-shell replaces dunst as notification server, and the lock screen is built with Quickshell `WlSessionLock` and PAM instead of hyprlock.
- Minimal Quickshell entry point (`shell.qml`) and development conventions (`DESIGN_PATTERNS.md` §21).
- Agent documentation moved to `ai_docs/` (skills now in `ai_docs/skills/`); added `CLAUDE.md` and `.claude/skills` symlink for Claude Code.
- Initial project documentation, OpenCode configuration and project skills.
