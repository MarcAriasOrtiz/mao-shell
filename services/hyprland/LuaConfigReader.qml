import Quickshell
import QtQuick
import qs.core

// Reads a Hyprland Lua configuration for an import (P5-016, P5-031), without
// changing it or running anything of it for real (luaConfigReader.lua).
//
//   mode: "rules" or "settings", what is read;
//   file: the one chosen, at first the user's own
//         $XDG_CONFIG_HOME/hypr/hyprland.lua, or MAO_SHELL_HYPR_RULES_CONFIG;
//   status: "idle", "reading", "ready" or "unavailable" (no lua, no file);
//   chooserError: "" or "missing" (the file dialog needs zenity);
//   read(): reads `file`; choose(title): opens a file dialog, then reads.
// Signal: finished(text) - what the reader printed, "" when it failed.
Scope {
    id: root

    property string mode: "rules"
    readonly property string file: d.file || Quickshell.env("MAO_SHELL_HYPR_RULES_CONFIG")
        || `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/hypr/hyprland.lua`
    readonly property string status: d.status
    readonly property string chooserError: d.chooserError

    signal finished(string text)

    function read() {
        if (reader.running)
            return;
        d.status = "reading";
        if (!reader.run()) {
            d.status = "unavailable";
            console.warn(log, "could not run lua to read the user's configuration");
        }
    }

    function choose(title: string) {
        if (chooser.running)
            return;
        d.chooserError = "";
        chooser.command = ["zenity", "--file-selection", `--title=${title}`, "--file-filter=Lua | *.lua", `--filename=${root.file.replace(/[^/]*$/, "")}`];
        if (!chooser.run())
            d.chooserError = "missing";
    }

    QtObject {
        id: d

        property string file: ""
        property string status: "idle"
        property string chooserError: ""
    }

    CommandRunner {
        id: reader

        label: `user configuration (${root.mode})`
        command: ["lua", Quickshell.shellPath("services/hyprland/luaConfigReader.lua"), root.file, root.mode]
        timeoutMs: 10000
        maxOutputChars: 1048576

        onFinished: result => {
            d.status = result.outcome === "ok" ? "ready" : "unavailable";
            root.finished(result.outcome === "ok" ? result.stdout : "");
        }
    }

    // The file dialog: no timeout to speak of, the user takes their time.
    CommandRunner {
        id: chooser

        label: "configuration file dialog"
        timeoutMs: 1800000

        onFinished: result => {
            const path = String(result.stdout ?? "").trim();
            // Cancel: exit 1 and nothing printed.
            if (result.outcome !== "ok" || path === "")
                return;
            if (!path.startsWith("/") || /[\u0000-\u001f]/.test(path)) {
                console.warn(log, "the file dialog gave an unusable path");
                return;
            }
            d.file = path;
            root.read();
        }
    }

    LoggingCategory {
        id: log

        name: "mao.services.luaconfig"
        defaultLogLevel: LoggingCategory.Info
    }
}
