pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.panels
import "trashLogic.js" as Logic

// The home trash (COMPONENT_SPECS.md §25), following the freedesktop Trash
// specification ($XDG_DATA_HOME/Trash, the one Dolphin uses too). Trashes of
// other drives are not listed.
//
//   - refresh(): lists it again (when the files view is shown; no polling);
//     items: [{ name, dir, path (original, "" when unusable), deleted (ms) }],
//     newest first; count; status: "idle", "loading", "ready" or "error";
//   - restore(name): moves the item back to its original path, never over an
//     existing file, creating the folder when needed;
//   - requestDelete(name) and requestEmpty(): delete one item, or every item,
//     for good after a confirmation (PanelService.confirm). Nothing outside
//     the trash directory is ever touched;
//   - each returns "" or a translation key; busy while one runs; error: the
//     key of the last failure, or "".
//
// File names are never logged. IPC: `qs ipc call trash refresh`, `list`,
// `restore <name>`, `remove <name>` (asks), `empty` (asks).
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    // MAO_SHELL_TRASH_DIR (a ".../Trash" directory) in nested sessions.
    readonly property string dir: Quickshell.env("MAO_SHELL_TRASH_DIR") || Logic.trashDir(Quickshell.env("XDG_DATA_HOME"), root.home)
    readonly property var items: d.items
    readonly property int count: d.items.length
    readonly property string status: d.status
    readonly property bool busy: actor.running
    readonly property string error: d.error

    function refresh(): bool {
        if (root.dir === "") {
            d.status = "error";
            return false;
        }
        if (lister.running)
            return true;
        if (d.status !== "ready")
            d.status = "loading";
        lister.command = ["sh", "-c", Logic.LIST_SCRIPT, "sh", root.dir];
        return lister.run();
    }

    function restore(name: string): string {
        const item = d.find(name);
        if (item === null)
            return d.fail("files.trash.error.notFound");
        if (item.path === "")
            return d.fail("files.trash.error.noPath");
        return d.act(Logic.RESTORE_SCRIPT, item, [item.path], "restore");
    }

    function requestDelete(name: string): string {
        const item = d.find(name);
        if (item === null)
            return d.fail("files.trash.error.notFound");
        return d.ask("delete", item);
    }

    function requestEmpty(): string {
        if (d.items.length === 0)
            return "files.trash.error.empty";
        return d.ask("empty", null);
    }

    QtObject {
        id: d

        property var items: []
        property string status: "idle"
        property string error: ""
        // The confirmation asked for: { id, kind, item }.
        property var pending: null

        function find(name: string): var {
            return Logic.validName(name) ? (d.items.find(i => i.name === name) ?? null) : null;
        }

        function fail(key: string): string {
            d.error = key;
            return key;
        }

        function ask(kind: string, item: var): string {
            if (actor.running)
                return "files.trash.error.busy";
            const id = PanelService.confirm({
                title: TranslationService.tr(kind === "empty" ? "files.trash.empty.title" : "files.trash.delete.title"),
                message: kind === "empty"
                    ? TranslationService.tr("files.trash.empty.message", { n: d.items.length })
                    : TranslationService.tr("files.trash.delete.message", { name: item.name }),
                confirmText: TranslationService.tr(kind === "empty" ? "files.trash.empty.confirm" : "files.trash.delete.confirm"),
                icon: "trash",
                destructive: true
            });
            if (id === 0)
                return d.fail("files.trash.error.confirm");
            d.pending = { id: id, kind: kind, item: item };
            return "";
        }

        function act(script: string, item: var, extra: var, label: string): string {
            if (actor.running)
                return "files.trash.error.busy";
            const args = item === null ? [root.dir] : [root.dir, item.name, Logic.encodedName(item.name)].concat(extra);
            actor.command = ["sh", "-c", script, "sh"].concat(args);
            actor.label = `trash ${label}`;
            if (!actor.run())
                return d.fail("files.trash.error.failed");
            d.error = "";
            return "";
        }
    }

    Connections {
        target: PanelService

        function onAnswered(id: int, accepted: bool) {
            if (d.pending === null || d.pending.id !== id)
                return;
            const pending = d.pending;
            d.pending = null;
            if (!accepted)
                return;
            if (pending.kind === "empty")
                d.act(Logic.EMPTY_SCRIPT, null, [], "empty");
            else if (d.find(pending.item.name) !== null)
                d.act(Logic.DELETE_SCRIPT, pending.item, [""], "delete");
            else
                d.fail("files.trash.error.notFound");
        }
    }

    CommandRunner {
        id: lister

        label: "trash list"
        timeoutMs: 15000
        maxOutputChars: 4194304
        onFinished: result => {
            if (result.outcome !== "ok") {
                d.status = "error";
                console.warn(log, `list ${result.outcome}`);
                return;
            }
            d.items = Logic.parseList(result.stdout, Logic.MAX_ITEMS);
            d.status = "ready";
            console.debug(log, `${d.items.length} item(s)`);
        }
    }

    CommandRunner {
        id: actor

        timeoutMs: 120000
        onFinished: result => {
            const key = result.outcome === "ok" ? "" : result.outcome === "failed" ? Logic.errorFor(result.exitCode) : "files.trash.error.failed";
            if (key !== "") {
                d.error = key;
                console.warn(log, `${actor.label}: ${result.outcome} (${result.exitCode})`);
            } else {
                console.info(log, `${actor.label} done`);
            }
            root.refresh();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.trash"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "trash"

        function refresh(): string {
            return root.refresh() ? "ok" : "error";
        }

        function list(): string {
            return JSON.stringify({ status: root.status, busy: root.busy, error: root.error, items: root.items });
        }

        function restore(name: string): string {
            const e = root.restore(name);
            return e === "" ? "ok" : e;
        }

        function remove(name: string): string {
            const e = root.requestDelete(name);
            return e === "" ? "asked" : e;
        }

        function empty(): string {
            const e = root.requestEmpty();
            return e === "" ? "asked" : e;
        }
    }
}
