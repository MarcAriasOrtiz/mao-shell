pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.services.config
import "iconOverrideLogic.js" as Logic

// Where each icon comes from. The base icons are assets/icons/ in the shell and
// are never changed. A file with the same name in
// $XDG_CONFIG_HOME/mao-shell/icons/ replaces a base icon, live.
//
// Returning to the base icons never deletes the user's files:
//   icons.custom (default true): false uses the base icons everywhere;
//   icons.base (default []):     names that keep the base icon.
//
// A file that is not a plain SVG drawing is ignored with a warning. If the
// directory is created while the shell runs, `qs ipc call icons reload` (or
// opening it again) finds it.
//
// importFile(name, path) copies an SVG chosen by the user into that directory
// as <name>.svg (the settings window, P4-027). It is checked like any user
// icon first, and it is never written anywhere else. `importState` follows it:
// { name, status: "reading" | "ok" | <translation key> }.
Singleton {
    id: root

    readonly property string userDir: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/mao-shell/icons`
    readonly property string status: "ready"

    // Names with a usable user file -> revision number.
    readonly property var custom: d.custom
    readonly property bool customEnabled: ConfigService.values.icons?.custom ?? true
    readonly property var baseNames: ConfigService.values.icons?.base ?? []
    readonly property var importState: d.importState

    function isCustom(name: string): bool {
        return Logic.usesCustom(name, Object.prototype.hasOwnProperty.call(d.custom, name), root.customEnabled, root.baseNames);
    }

    // File URL of an icon. The revision makes an edited file load again.
    function source(name: string): string {
        if (root.isCustom(name))
            return `file://${root.userDir}/${name}.svg?r=${d.custom[name]}`;
        return `file://${Quickshell.shellPath("assets/icons")}/${name}.svg`;
    }

    // Uses the base icon (or the user's again) for one name. Returns "" or the
    // reason it was refused.
    function setBase(name: string, base: bool): string {
        if (Logic.nameOf(`${name}.svg`) === "")
            return "invalid icon name";
        const rest = root.baseNames.filter(n => n !== name);
        return ConfigService.set("icons.base", base ? rest.concat([name]) : rest);
    }

    // Starts copying `path` (absolute, or starting with ~/) as the icon
    // `name`. Returns "" when started, or a translation key.
    function importFile(name: string, path: string): string {
        if (Logic.nameOf(`${name}.svg`) === "")
            return "settings.icons.error.name";
        const file = Logic.importPath(path, Quickshell.env("HOME") ?? "");
        if (file === "")
            return "settings.icons.error.path";
        if (d.importing)
            return "settings.icons.error.busy";
        d.importing = true;
        d.importState = { name: name, status: "reading" };
        importer.target = name;
        importer.path = "";
        importer.path = file;
        return "";
    }

    function reload(): void {
        folder.folder = "";
        folder.folder = `file://${root.userDir}`;
    }

    QtObject {
        id: d

        property var custom: ({})
        property int revision: 0
        property bool importing: false
        property var importState: ({ name: "", status: "" })

        function finishImport(status) {
            d.importState = { name: importer.target, status: status };
            d.importing = false;
            importer.path = "";
            if (status !== "ok")
                console.warn(log, `icon ${importer.target} not replaced: ${status}`);
        }

        function accept(name, text) {
            const problem = Logic.problem(text);
            if (problem !== "") {
                console.warn(log, `ignoring ${name}.svg: ${problem}`);
                d.remove(name);
                return;
            }
            d.revision += 1;
            const next = Object.assign({}, d.custom);
            next[name] = d.revision;
            d.custom = next;
        }

        function remove(name) {
            if (!Object.prototype.hasOwnProperty.call(d.custom, name))
                return;
            const next = Object.assign({}, d.custom);
            delete next[name];
            d.custom = next;
        }
    }

    // Reads the chosen file; nothing is written until it passes the check.
    FileView {
        id: importer

        property string target: ""

        printErrors: false
        onLoaded: {
            if (!d.importing || importer.path === "")
                return;
            const text = importer.text();
            const problem = Logic.problem(text);
            if (problem !== "") {
                d.finishImport(Logic.problemKey(problem));
                return;
            }
            writer.path = `${root.userDir}/${importer.target}.svg`;
            writer.setText(text);
        }
        onLoadFailed: err => {
            if (d.importing && importer.path !== "")
                d.finishImport(err === FileViewError.FileNotFound ? "settings.icons.error.missing" : "settings.icons.error.read");
        }
    }

    FileView {
        id: writer

        printErrors: false
        onSaved: {
            // Show the new file: back from the base icon, and the directory
            // may be new.
            if (root.baseNames.includes(importer.target))
                root.setBase(importer.target, false);
            root.reload();
            console.info(log, `icon ${importer.target} replaced`);
            d.finishImport("ok");
        }
        onSaveFailed: err => d.finishImport("settings.icons.error.write")
    }

    LoggingCategory {
        id: log
        name: "mao.services.icons"
        defaultLogLevel: LoggingCategory.Info
    }

    FolderListModel {
        id: folder

        folder: `file://${root.userDir}`
        nameFilters: ["*.svg"]
        showDirs: false
        showDotAndDotDot: false
        showOnlyReadable: true
    }

    // Without the directory, FolderListModel lists another one; each file is
    // therefore read from userDir only, and a missing one is ignored.
    Instantiator {
        model: folder

        delegate: FileView {
            id: file

            required property string fileName
            readonly property string iconName: Logic.nameOf(file.fileName)

            path: file.iconName === "" ? "" : `${root.userDir}/${file.fileName}`
            watchChanges: true
            printErrors: false
            onLoaded: d.accept(file.iconName, file.text())
            onFileChanged: file.reload()
            onLoadFailed: d.remove(file.iconName)
            Component.onDestruction: d.remove(file.iconName)
        }
    }

    IpcHandler {
        target: "icons"

        // { custom: [names with a user file], base: [...], enabled }
        function list(): string {
            return JSON.stringify({ custom: Object.keys(d.custom).sort(), base: root.baseNames, enabled: root.customEnabled });
        }

        function source(name: string): string {
            return root.source(name);
        }

        // Back to the base icon, and back to the user's.
        function reset(name: string): string {
            return root.setBase(name, true) || "ok";
        }

        function restore(name: string): string {
            return root.setBase(name, false) || "ok";
        }

        // Every base icon (true) or the user's icons (false).
        function resetAll(base: bool): string {
            return ConfigService.set("icons.custom", !base) || "ok";
        }

        function reload(): void {
            root.reload();
        }

        // Copies a file as an icon; `importState` tells how it went.
        function importFile(name: string, path: string): string {
            return root.importFile(name, path) || "started";
        }

        function importState(): string {
            return JSON.stringify(root.importState);
        }
    }
}
