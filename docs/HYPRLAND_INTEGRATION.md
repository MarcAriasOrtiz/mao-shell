# Hyprland Integration — Proposed Changes

This document lists the changes mao-shell needs in the user's Hyprland configuration. **None of them is applied.** Each one is applied only with the user's authorization, after a backup and after showing the exact change (`AGENTS.md` §9, `COMPONENT_SPECS.md` §41). Until then they exist only in the nested test config written by `scripts/run-nested.sh`.

The user's configuration is Lua (`~/.config/hypr/hyprland.lua` and `configs/*.lua`, inspected read-only on 2026-12-01).

## Global shortcuts (P2-008)

mao-shell registers these global shortcuts with Hyprland under the appid `mao-shell` (`services/hyprland/shortcutLogic.js`):

| Shortcut | Action |
|---|---|
| `mao-shell:panel-clock` | Toggle the clock panel on the focused monitor. |
| `mao-shell:launcher` | Toggle the launcher on the focused monitor (P4-004). |
| `mao-shell:power-menu` | Toggle the power menu on the focused monitor (P4-007). |
| `mao-shell:dashboard` | Toggle the General Dashboard on the focused monitor (P4-016). |
| `mao-shell:settings` | Open the settings window, or bring it to the front (P4-019). No bind is proposed yet. |
| `mao-shell:screenshot` | A region screenshot with flameshot, saved in the screenshot folder (P4-022). No bind is proposed: the user's `Print` binds already run flameshot directly. |
| `mao-shell:screenshot-folder` | Open the screenshot folder (P4-022). No bind is proposed yet. |
| `mao-shell:wallpapers` | Toggle the wallpaper selector on the focused monitor (P4-018). No bind is proposed yet: `SUPER + D` runs the user's own Rofi selector, and `SUPER + W` (§29.3) is to be checked at the production switch. The nested test config uses F4. |
| `mao-shell:panel-close` | Close the open panel. Escape already does this while a pinned panel is open. |
| `mao-shell:lock` | Lock the session with mao-shell's lock screen (P5-017). No bind is proposed: hyprlock stays the user's locker until they choose. |
| `mao-shell:action-<keyword>` | Run one of the user's launcher actions (P5-019). Registered only for the actions with "Global keyboard shortcut" on (Settings → Launcher → Actions); the user binds them. |

Proposed binds, added to `configs/keybindings.lua`:

```lua
hl.bind(mainMod .. " + ALT + C", hl.dsp.global("mao-shell:panel-clock"))
hl.bind(mainMod .. " + SPACE", hl.dsp.global("mao-shell:launcher"))
hl.bind(mainMod .. " + ALT + P", hl.dsp.global("mao-shell:power-menu"))
hl.bind(mainMod .. " + ALT + D", hl.dsp.global("mao-shell:dashboard"))
```

- `SUPER + ALT + P` is not bound in the user's configuration; `SUPER + P` is (pseudo-tiling). The nested test config uses F1 (launcher), F2 (power menu) and F3 (dashboard).
- `SUPER + ALT + D` was free and was added to the user's `keybindings.lua` at their request (2026-12-04, after `SUPER + D`; backup in `~/.local/state/mao-shell/backups/`). `SUPER + D` stays the user's wallpaper selector script. It does nothing until mao-shell runs in the real session.
- `SUPER + SPACE` is not bound in the user's configuration (checked 2026-12-02); Rofi keeps its own bind.

- `SUPER + C` is not proposed. The user's configuration already binds it to closing the window (`keybindings.lua`, line 17). The nested test config uses it only because that config has no other binds.
- `SUPER + ALT + C` is not bound in the user's configuration.
- `panel-close` needs no bind: Escape and a click outside close a pinned panel.

## Layer blur for the frame (P2-002)

Since 2026-12-22 mao-shell applies these rules itself, live, at start and after a configuration reload (`services/hyprland/LayerBlurService.qml`), so nothing has to be added. They are kept here for a configuration that wants them anyway.

The frame's blur needs a layer rule. It is added next to the existing ones in `configs/windowrules.lua`, using the local `layerrule` helper already defined there:

```lua
layerrule("mao-shell-frame", { blur = true, ignore_alpha = 0 })
layerrule("mao-shell-overlay", { blur = true, ignore_alpha = 0.7 }) -- launcher box, not its dimmed background (P4-004)
layerrule("mao-shell-panel", { blur = true, ignore_alpha = 0 }) -- lateral panels (P4-003)
layerrule("mao-shell-scrim", { blur = true, ignore_alpha = 0 }) -- launcher and power menu: the whole screen behind them (P5-012)
```

## Not proposed yet

Replacing Waybar (`configs/auto_start.lua`) and starting mao-shell with the session: the lines are in [INSTALL.md](INSTALL.md). They are applied to the user's files only with their authorization.
