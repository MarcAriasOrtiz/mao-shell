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
Singleton {
    id: root

    readonly property string userDir: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/mao-shell/icons`
    readonly property string status: "ready"

    // Names with a usable user file -> revision number.
    readonly property var custom: d.custom
    readonly property bool customEnabled: ConfigService.values.icons?.custom ?? true
    readonly property var baseNames: ConfigService.values.icons?.base ?? []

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

    function reload(): void {
        folder.folder = "";
        folder.folder = `file://${root.userDir}`;
    }

    QtObject {
        id: d

        property var custom: ({})
        property int revision: 0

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
    }
}
