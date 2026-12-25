# Installing mao-shell

The installed mao-shell is a release, apart from the project's folder: working on the project never changes it. It changes only with `mao-shell update`.

## Install

Needs `git`, Quickshell (`qs`) and Hyprland (README, Requirements). Nothing needs root.

```sh
scripts/install.sh            # the latest release; --dry-run only tells
```

| Path | Contents |
|---|---|
| `~/.local/share/mao-shell/releases/X.Y.Z` | The release in use and the one before |
| `~/.local/share/mao-shell/current`, `previous` | Links to them |
| `~/.local/bin/mao-shell` | The command |
| `~/.config/mao-shell` | Your settings: kept, and copied to `~/.local/state/mao-shell/backups` before each change of version |

## Everyday use

| Command | What it does |
|---|---|
| `mao-shell start` | Starts it and ends Waybar and Dunst |
| `mao-shell stop` | Stops it and starts Waybar and Dunst again |
| `mao-shell restart`, `status`, `log` | Restart, state and log |
| `mao-shell update` | Installs the latest release and restarts. If it does not stay up, the version before comes back by itself |
| `mao-shell update --check` | Only tells which one it would install |
| `mao-shell rollback` | Goes back to the version before |

If mao-shell ends by itself it is started again. If it ends three times in a row within a minute each, Waybar and Dunst are started instead.

## Start it with Hyprland

`install.sh` never changes Hyprland's files. Back them up first, then:

1. In the autostart, replace Waybar and Dunst with the start command, by its full path (`~/.local/bin` may not be in Hyprland's `PATH`):

   ```lua
   home .. "/.local/bin/mao-shell start",
   ```

2. Bind the keys you want ([HYPRLAND_INTEGRATION.md](HYPRLAND_INTEGRATION.md) has every shortcut):

   ```lua
   hl.bind(mainMod .. " + R", hl.dsp.global("mao-shell:launcher"))
   ```

A bound shortcut does nothing while mao-shell is not running.

## Login screen (optional)

`mao-shell login-theme install` installs mao-shell's theme for SDDM (Qt 6). It shows each command that needs root and `sudo` asks for your password; `--dry-run` only shows them. It adds three things and changes no file of SDDM:

- `/usr/share/sddm/themes/mao-shell`: the theme.
- `/var/lib/mao-shell-login`: the background and colours, yours, which mao-shell keeps up to date.
- `/etc/sddm.conf.d/zz-mao-shell.conf`: chooses the theme.

`mao-shell login-theme uninstall` removes them, and the theme from before is back. If the login screen ever fails: Ctrl+Alt+F3, log in, and `sudo rm /etc/sddm.conf.d/zz-mao-shell.conf && sudo systemctl restart sddm`. After an update of mao-shell that changes the theme (its changelog says so), run `install` again.

## Trying the project's version

`scripts/test_shell.sh` stops the installed mao-shell and starts the one in the project's folder; `scripts/close_test.sh` goes back. Both use the same settings.

## Uninstall

`scripts/uninstall.sh` removes the releases and the command and starts Waybar and Dunst. Settings, statistics and backups are kept. Take your own lines out of Hyprland's files.
