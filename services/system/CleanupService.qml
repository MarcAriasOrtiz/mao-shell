pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.applications
import qs.services.config
import qs.services.panels
import "cleanupLogic.js" as Logic

// What can be freed on the disk (COMPONENT_SPECS.md §42, P7-001).
// scripts/cleanup.sh measures and removes; here only what to ask it.
//
//   - scan(): measures again (when it is shown; no polling);
//     items: [{ id, level ("safe", "deep"), owner ("user", "root"),
//     state ("ready", "busy": its application is running), bytes }], largest
//     first; total: their sum; status: "idle", "loading", "ready" or "error";
//     disk: { used, size } in bytes, or null; refresh(age): scan() unless
//     it was done less than `age` ms ago;
//   - showContents(id): contents[id] = [{ name, bytes }], up to 200;
//   - requestClean(ids): the user's ones after a confirmation
//     (PanelService.confirm), the system's in a terminal, which asks and takes
//     the password. Returns "" or a translation key;
//   - cleaning; left: { id: 0..1 } while it cleans, what is left of each;
//     freed: bytes of the last cleanup made here, measured once it ends; error: a
//     key, or "";
//   - findLarge(): large = [{ path, name, folder, bytes, modified }], files of
//     more than 100 MB in the home, largest first, null until it is asked;
//     requestDiscard(paths): to the trash after a confirmation; discarded:
//     { moved, bytes } of the last time, or null. The space is freed when the
//     trash is emptied. File names are never logged;
//   - history: [{ time (ms), freed, ids }], newest first.
//
// IPC: `qs ipc call cleanup scan`, `list`, `contents <id>`, `large`,
// `discard <path>` (asks), `clean "<id> <id>"` (asks).
Singleton {
    id: root

    readonly property var items: d.items
    readonly property real total: Logic.sum(d.items)
    readonly property string status: d.status
    readonly property bool scanning: scanner.running
    readonly property var disk: d.disk
    readonly property var left: d.left
    readonly property var contents: d.contents
    readonly property bool cleaning: cleaner.running
    readonly property real freed: d.freed
    readonly property string error: d.error
    readonly property var history: d.history
    readonly property var large: d.large
    readonly property bool finding: finder.running
    readonly property bool discarding: discarder.running
    readonly property var discarded: d.discarded
    readonly property string script: Quickshell.shellPath("scripts/cleanup.sh")
    readonly property string historyPath: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/mao-shell/cleanups.tsv`

    function scan() {
        // Measuring while it removes would show half of it: done at the end.
        if (cleaner.running)
            return;
        if (scanner.running) {
            d.again = true;
            return;
        }
        if (d.status !== "ready")
            d.status = "loading";
        scanner.command = ["bash", root.script, "scan", "--plain"];
        if (!scanner.run())
            d.status = "error";
    }

    function refresh(age: real) {
        if (d.status === "idle" || d.status === "error" || Date.now() - d.scanned > age)
            root.scan();
    }

    function showContents(id: string) {
        if (lister.running || !Logic.IDS.includes(id))
            return;
        lister.shown = id;
        lister.command = ["bash", root.script, "show", id, "--plain"];
        lister.run();
    }

    function findLarge() {
        if (discarder.running)
            return;
        finder.command = ["bash", root.script, "large", "--plain"];
        finder.run();
    }

    function requestDiscard(paths: var): string {
        if (discarder.running || d.pending !== null)
            return "cleanup.error.busy";
        const chosen = (d.large ?? []).filter(f => paths.includes(f.path));
        if (chosen.length === 0)
            return "cleanup.error.nothing";
        const id = PanelService.confirm({
            title: TranslationService.tr(chosen.length === 1 ? "cleanup.discard.one" : "cleanup.discard.title", { n: chosen.length }),
            message: TranslationService.tr("cleanup.discard.message", { names: chosen.slice(0, 5).map(f => f.name).join(", ") + (chosen.length > 5 ? "…" : ""), size: root.formatSize(Logic.sum(chosen)) }),
            confirmText: TranslationService.tr("cleanup.discard.accept"),
            icon: "trash",
            destructive: true
        });
        if (id === 0)
            return "cleanup.error.confirm";
        d.pending = { id: id, files: chosen.map(f => f.path) };
        return "";
    }

    function requestClean(ids: var): string {
        if (cleaner.running || d.pending !== null)
            return "cleanup.error.busy";
        const chosen = Logic.choose(d.items, ids);
        if (chosen.user.length + chosen.root.length === 0)
            return "cleanup.error.nothing";
        if (chosen.user.length === 0)
            return d.openTerminal(chosen.root);
        const id = PanelService.confirm({
            title: TranslationService.tr("cleanup.confirm.title", { size: root.formatSize(Logic.sum(chosen.user)) }),
            message: TranslationService.tr("cleanup.confirm.message", { names: chosen.user.map(i => root.nameOf(i.id)).join(", ") }),
            confirmText: TranslationService.tr("cleanup.confirm.accept"),
            icon: "trash",
            destructive: true
        });
        if (id === 0)
            return "cleanup.error.confirm";
        d.pending = { id: id, chosen: chosen };
        return "";
    }

    function nameOf(id: string): string {
        return TranslationService.tr(`cleanup.item.${id}`);
    }

    function formatSize(bytes: real): string {
        return Logic.size(bytes, TranslationService.locale);
    }

    QtObject {
        id: d

        property var items: []
        property string status: "idle"
        property string error: ""
        property real freed: 0
        property var history: []
        property var disk: null
        property var large: null
        property var discarded: null
        property var left: ({})
        property var contents: ({})
        property real scanned: 0
        property bool again: false
        // The confirmation asked for: { id, chosen } or { id, files }.
        property var pending: null

        function openTerminal(items: var): string {
            return ApplicationService.runInTerminal(Logic.terminalCommand(root.script, items.map(i => i.id), TranslationService.tr("updates.close")));
        }
    }

    Connections {
        target: PanelService

        function onAnswered(id: int, accepted: bool) {
            if (d.pending === null || d.pending.id !== id)
                return;
            const { chosen, files } = d.pending;
            d.pending = null;
            if (!accepted)
                return;
            if (files !== undefined) {
                d.discarded = null;
                discarder.command = ["bash", root.script, "discard", "--plain", "--yes", "--"].concat(files);
                d.error = discarder.run() ? "" : "cleanup.error.failed";
                return;
            }
            cleaner.command = ["bash", root.script, "clean", "--plain", "--yes"].concat(chosen.user.map(i => i.id));
            d.freed = 0;
            d.left = {};
            d.error = cleaner.run() ? "" : "cleanup.error.failed";
            if (chosen.root.length > 0) {
                const failed = d.openTerminal(chosen.root);
                if (failed !== "")
                    d.error = failed;
            }
        }
    }

    CommandRunner {
        id: scanner

        label: "cleanup scan"
        timeoutMs: 120000
        onFinished: result => {
            d.status = result.outcome === "ok" ? "ready" : "error";
            if (result.outcome === "ok") {
                d.items = Logic.parseScan(result.stdout);
                d.disk = Logic.parseDisk(result.stdout);
                d.scanned = Date.now();
                // What was read before may not be there any more.
                d.contents = {};
                d.left = {};
            }
            if (d.again) {
                d.again = false;
                root.scan();
            }
        }
    }

    CommandRunner {
        id: finder

        label: "cleanup large files"
        timeoutMs: 60000
        maxOutputChars: 4194304
        onFinished: result => {
            if (result.outcome === "ok")
                d.large = Logic.parseLarge(result.stdout, Quickshell.env("MAO_SHELL_CLEANUP_ROOT") ? `${Quickshell.env("MAO_SHELL_CLEANUP_ROOT")}/home` : Quickshell.env("HOME"));
            else
                d.error = "cleanup.failed";
        }
    }

    CommandRunner {
        id: discarder

        label: "cleanup discard"
        timeoutMs: 600000
        onFinished: result => {
            const done = Logic.parseDiscard(result.stdout);
            d.discarded = { moved: done.moved, bytes: done.bytes };
            d.error = result.outcome !== "ok" || done.failed > 0 ? "cleanup.error.discard" : done.busy > 0 ? "cleanup.error.inUse" : "";
            root.findLarge();
            // The trash holds them now.
            root.scan();
        }
    }

    CommandRunner {
        id: lister

        property string shown: ""

        label: "cleanup contents"
        timeoutMs: 60000
        onFinished: result => {
            if (result.outcome === "ok")
                d.contents = Object.assign({}, d.contents, { [lister.shown]: Logic.parseContents(result.stdout) });
        }
    }

    CommandRunner {
        id: cleaner

        label: "cleanup"
        timeoutMs: 1800000
        lines: true
        onLine: text => {
            const part = Logic.parseProgress(text);
            const item = part === null ? undefined : d.items.find(i => i.id === part.id);
            if (item === undefined)
                return;
            d.freed += part.bytes;
            d.left = Object.assign({}, d.left, { [part.id]: Math.max(0, (d.left[part.id] ?? 1) - part.bytes / item.bytes) });
        }
        onFinished: result => {
            const done = Logic.parseClean(result.stdout);
            d.freed = done.freed;
            if (result.outcome !== "ok" || done.failed.length > 0)
                d.error = "cleanup.error.failed";
            else if (done.busy.length > 0)
                d.error = "cleanup.error.inUse";
            console.info(log, `${result.outcome}, ${done.freed} bytes freed`);
            file.reload();
            root.scan();
        }
    }

    // The terminal writes here too: then what is left is measured again.
    FileView {
        id: file

        path: root.historyPath
        printErrors: false
        watchChanges: true
        onFileChanged: {
            file.reload();
            if (d.status !== "idle")
                root.scan();
        }
        onLoaded: d.history = Logic.parseHistory(file.text())
    }

    LoggingCategory {
        id: log
        name: "mao.services.cleanup"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "cleanup"

        function scan(): string {
            root.scan();
            return "ok";
        }

        function list(): string {
            return JSON.stringify({ status: root.status, cleaning: root.cleaning, total: root.total, freed: root.freed, error: root.error, disk: root.disk, contents: root.contents, large: root.large, discarded: root.discarded,
                items: root.items, history: root.history });
        }

        function contents(id: string): string {
            root.showContents(id);
            return "ok";
        }

        function large(): string {
            root.findLarge();
            return "ok";
        }

        function discard(path: string): string {
            const e = root.requestDiscard([path]);
            return e === "" ? "asked" : e;
        }

        function clean(ids: string): string {
            const e = root.requestClean(ids.split(" "));
            return e === "" ? "asked" : e;
        }
    }
}
