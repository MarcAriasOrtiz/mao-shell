pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import "shortcutLogic.js" as Logic

// Read-only review of the Hyprland binds (P4-029, COMPONENT_SPECS.md §29):
// the key bound to each mao-shell global shortcut, every live bind and the
// keys used twice. Nothing here writes the Hyprland configuration.
//
// refresh() reads `hyprctl binds -j`. With a Lua configuration, whose live
// binds do not name their target, it then reads the configuration file and
// the files it requires (at most 40), with `cat`, to find
// hl.bind(<keys>, hl.dsp.global("mao-shell:<name>")). The file is
// MAO_SHELL_HYPR_CONFIG (the nested session's) or
// $XDG_CONFIG_HOME/hypr/hyprland.lua. Nothing is polled: the settings
// section asks for a refresh when shown, and HyprlandService calls
// configReloaded() after a Hyprland reload.
//
//   - status: "idle" (never read), "loading", "ready", "unavailable" (no
//     hyprctl) or "error" (unreadable bind list);
//   - shortcuts: shortcutLogic.overview rows;
//   - binds: every live bind; conflicts: shortcutLogic.conflicts;
//   - configPath, configFiles (files read), configError ("" or why the
//     configuration could not be read; the live binds are still shown).
//
// IPC: `qs ipc call binds refresh`, `snapshot`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var shortcuts: Logic.overview(Logic.SHORTCUTS, d.binds, d.fileBinds)
    readonly property var binds: d.binds
    readonly property var conflicts: Logic.conflicts(d.binds)
    readonly property string configPath: d.configPath
    readonly property var configFiles: d.files
    readonly property string configError: d.configError

    function refresh(): bool {
        if (d.status === "loading")
            return true;
        d.status = "loading";
        d.queue = [];
        // A missing hyprctl is looked up again, in case it was installed since.
        bindsRunner.recheck();
        if (!bindsRunner.run()) {
            d.status = bindsRunner.status === "unavailable" ? "unavailable" : "error";
            return false;
        }
        return true;
    }

    QtObject {
        id: d

        property string status: "idle"
        property var binds: []
        property var fileBinds: []
        property var files: []
        property var queue: []
        property var pendingBinds: []
        property var pendingFiles: []
        property string configError: ""
        readonly property string configPath: {
            const override = Quickshell.env("MAO_SHELL_HYPR_CONFIG") || "";
            if (override !== "")
                return override;
            const home = Quickshell.env("XDG_CONFIG_HOME") || `${Quickshell.env("HOME") || ""}/.config`;
            return `${home}/hypr/hyprland.lua`;
        }
        readonly property string configDir: d.configPath.slice(0, d.configPath.lastIndexOf("/") + 1)

        function finish(error: string) {
            d.fileBinds = d.pendingBinds;
            d.files = d.pendingFiles;
            d.configError = error;
            d.status = "ready";
            console.info(log, `binds read: ${d.binds.length} live, ${d.fileBinds.length} mao-shell bind(s) in ${d.files.length} file(s)${error !== "" ? `; ${error}` : ""}`);
        }

        function next() {
            const path = d.queue.shift();
            if (path === undefined) {
                d.finish("");
                return;
            }
            fileRunner.path = path;
            fileRunner.command = ["cat", "--", path];
            if (!fileRunner.run())
                d.finish(`cannot read ${path}`);
        }

        function read(path: string, text: string) {
            const scan = Logic.scanLua(text);
            d.pendingFiles = d.pendingFiles.concat([path]);
            d.pendingBinds = d.pendingBinds.concat(scan.binds);
            for (const module of scan.requires) {
                const rel = Logic.requirePath(module);
                const file = rel === "" ? "" : d.configDir + rel;
                if (file !== "" && !d.pendingFiles.includes(file) && !d.queue.includes(file) && d.pendingFiles.length + d.queue.length < Logic.MAX_FILES)
                    d.queue.push(file);
            }
            d.next();
        }
    }

    CommandRunner {
        id: bindsRunner

        label: "hyprctl binds"
        command: ["hyprctl", "binds", "-j"]
        timeoutMs: 5000
        // A missing program ends the run without `finished`.
        onStatusChanged: if (bindsRunner.status === "unavailable" && d.status === "loading") d.status = "unavailable"
        onFinished: result => {
            const parsed = result.outcome === "ok" ? Logic.parseBinds(result.stdout) : null;
            if (parsed === null) {
                d.status = "error";
                console.warn(log, `hyprctl binds: ${result.outcome === "ok" ? "unreadable output" : result.outcome}`);
                return;
            }
            d.binds = parsed;
            d.pendingBinds = [];
            d.pendingFiles = [];
            // Only Lua binds hide their target; conf binds name it.
            if (!/HL\.Dispatcher\(/.test(result.stdout)) {
                d.finish("");
                return;
            }
            d.queue = [d.configPath];
            d.next();
        }
    }

    CommandRunner {
        id: fileRunner

        property string path: ""

        label: "hyprland config"
        timeoutMs: 5000
        onStatusChanged: if (fileRunner.status === "unavailable" && d.status === "loading") {
            d.queue = [];
            d.finish("cat is not available");
        }
        maxOutputChars: 524288
        onFinished: result => {
            if (result.outcome !== "ok") {
                d.queue = [];
                d.finish(`cannot read ${fileRunner.path}`);
                return;
            }
            d.read(fileRunner.path, result.stdout);
        }
    }

    // Hyprland reloaded its configuration (HyprlandService): read the binds
    // again, once they have been read.
    function configReloaded() {
        if (d.status === "ready" || d.status === "error")
            root.refresh();
    }

    LoggingCategory {
        id: log
        name: "mao.services.hyprland"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "binds"

        function refresh(): string {
            return root.refresh() ? "ok" : root.status;
        }

        function snapshot(): string {
            return JSON.stringify({ status: root.status, shortcuts: root.shortcuts, conflicts: root.conflicts.map(c => ({ combo: c.combo, submap: c.submap, dispatchers: c.binds.map(b => b.dispatcher) })),
                binds: root.binds.length, files: root.configFiles, configError: root.configError });
        }
    }
}
