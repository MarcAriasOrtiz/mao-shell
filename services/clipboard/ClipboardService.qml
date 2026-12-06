pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.panels
import "clipboardLogic.js" as Logic

// Clipboard history on the installed cliphist (COMPONENT_SPECS.md §26).
//
// Recording (decided 2026-12-05): mao-shell runs its own watchers,
// `wl-paste --type text|image --watch <store script>`, while
// `clipboard.recording` is on, with `clipboard.maxItems` as cliphist's limit.
// cliphist skips copies marked as passwords (wl-clipboard's
// CLIPBOARD_STATE=sensitive), and what was already copied when a watcher
// starts (after a pause, for example) is not kept. When another cliphist watcher already serves
// the same Wayland display (the user's Hyprland autostart, until the
// production switch) mao-shell starts none, so nothing is stored twice;
// recorder is then "external" and recording cannot be paused from here.
//
//   - status: "ready", "initializing" or "unavailable" (cliphist, wl-paste or
//     wl-copy missing);
//   - recorder: "mao-shell", "paused", "external" or "none" (not known yet,
//     or no Wayland display);
//   - items: [{ id, text, image }] (clipboardLogic.parseList), read by
//     refresh(); nothing is polled: views refresh when they open;
//   - preview(id) reads one item for display: previewText, or previewImage
//     (a file in $XDG_RUNTIME_DIR/mao-shell/clipboard, readable only by the
//     user, removed by clearPreview());
//   - copy(id), remove(id), requestClear() (asks for confirmation, then
//     wipes). Each returns "" or a translation key.
//
// Contents go only through pipes between cliphist and wl-copy and are never
// logged. The database is cliphist's default, or MAO_SHELL_CLIPHIST_DB
// (tests and nested sessions use a temporary one).
//
// IPC: `qs ipc call clipboard refresh`, `items`, `copy <id>`, `remove <id>`,
// `preview <id>`, `clear` (asks), `status`.
Singleton {
    id: root

    readonly property string db: Quickshell.env("MAO_SHELL_CLIPHIST_DB")
        || `${Quickshell.env("XDG_CACHE_HOME") || `${Quickshell.env("HOME")}/.cache`}/cliphist/db`
    readonly property string previewDir: Quickshell.env("MAO_SHELL_CLIPBOARD_PREVIEW_DIR")
        || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/clipboard`
    readonly property string status: d.tools === null ? "initializing" : d.tools ? "ready" : "unavailable"
    readonly property string errorString: d.tools === false ? "cliphist, wl-paste or wl-copy is not installed" : ""
    readonly property bool available: root.status === "ready"
    readonly property bool recordingSetting: ConfigService.values.clipboard?.recording ?? true
    readonly property int maxItems: Logic.maxItems(ConfigService.values.clipboard?.maxItems)
    // Watchers need a Wayland display (headless tests have none).
    readonly property bool wayland: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
    readonly property string recorder: !root.available || !root.wayland || d.external === null ? "none"
        : d.external ? "external" : root.recordingSetting ? "mao-shell" : "paused"
    readonly property var items: d.items
    readonly property bool loading: lister.running
    readonly property string previewId: d.previewId
    readonly property string previewText: d.previewText
    readonly property string previewImage: d.previewImage

    function refresh(): bool {
        if (!root.available)
            return false;
        return lister.running || lister.run();
    }

    function filter(query: string, imageWords: var): var {
        return Logic.filter(d.items, query, imageWords);
    }

    function queryOf(text: string): var {
        return Logic.query(text);
    }

    function copy(id: string): string {
        return d.act(Logic.COPY_SCRIPT, id, "copy");
    }

    function remove(id: string): string {
        return d.act(Logic.DELETE_SCRIPT, id, "delete");
    }

    function preview(id: string) {
        if (!root.available || !Logic.validId(id) || id === d.previewId)
            return;
        const item = d.items.find(i => i.id === id);
        if (!item)
            return;
        d.previewId = id;
        d.previewText = "";
        d.previewImage = "";
        previewer.cancel();
        if (item.image) {
            previewer.image = true;
            previewer.command = ["sh", "-c", Logic.PREVIEW_SCRIPT, "sh", root.db, id, root.previewDir];
        } else {
            previewer.image = false;
            previewer.command = ["cliphist", "-db-path", root.db, "decode", id];
        }
        previewer.pending = id;
        d.startPreview();
    }

    function clearPreview() {
        d.previewId = "";
        d.previewText = "";
        d.previewImage = "";
        previewer.cancel();
        cleaner.run();
    }

    function requestClear(): string {
        if (!root.available)
            return "clipboard.error.unavailable";
        const id = PanelService.confirm({
            title: TranslationService.tr("clipboard.clear.title"),
            message: TranslationService.tr("clipboard.clear.message"),
            confirmText: TranslationService.tr("clipboard.clear.confirm"),
            icon: "trash",
            destructive: true
        });
        // No confirmation (another one open, or no monitor): nothing is cleared.
        if (id === 0)
            return "clipboard.error.confirm";
        d.pendingClear = id;
        return "";
    }

    QtObject {
        id: d

        // null until checked.
        property var tools: null
        property var external: null
        property var items: []
        property string previewId: ""
        property string previewText: ""
        property string previewImage: ""
        property int pendingClear: 0
        property string lastAction: ""

        function act(script: string, id: string, label: string): string {
            if (!root.available)
                return "clipboard.error.unavailable";
            if (!Logic.validId(id) || !d.items.some(i => i.id === id))
                return "clipboard.error.notFound";
            if (actor.running)
                return "clipboard.error.busy";
            d.lastAction = label;
            actor.command = ["sh", "-c", script, "sh", root.db, id];
            return actor.run() ? "" : "clipboard.error.failed";
        }

        function startPreview() {
            if (!previewer.running)
                previewer.run();
        }
    }

    // Which tools exist, once.
    CommandRunner {
        id: tools

        label: "clipboard tools"
        command: ["sh", "-c", "command -v cliphist && command -v wl-paste && command -v wl-copy"]
        timeoutMs: 5000
        onFinished: result => {
            d.tools = result.outcome === "ok";
            if (d.tools)
                watchers.run();
            else
                console.info(log, "unavailable: cliphist, wl-paste or wl-copy is not installed");
        }
    }

    // Whether another cliphist watcher serves this display.
    CommandRunner {
        id: watchers

        label: "clipboard watchers"
        command: ["sh", "-c", Logic.WATCHERS_SCRIPT, "sh", Quickshell.env("WAYLAND_DISPLAY") || "wayland-0"]
        timeoutMs: 5000
        onFinished: result => {
            d.external = result.outcome === "ok" && result.stdout.trim() === "external";
            console.info(log, d.external ? "another cliphist watcher records this display; mao-shell does not start its own"
                : `recording ${root.recordingSetting ? "on" : "paused"}, limit ${root.maxItems}`);
        }
    }

    CommandStream {
        label: "clipboard text watcher"
        command: Logic.watcher("text", root.previewDir, root.db, root.maxItems)
        enabled: root.recorder === "mao-shell"
    }

    CommandStream {
        label: "clipboard image watcher"
        command: Logic.watcher("image", root.previewDir, root.db, root.maxItems)
        enabled: root.recorder === "mao-shell"
    }

    CommandRunner {
        id: lister

        label: "clipboard list"
        command: ["cliphist", "-db-path", root.db, "-preview-width", String(Logic.PREVIEW_WIDTH), "list"]
        timeoutMs: 10000
        maxOutputChars: 4194304
        onFinished: result => {
            // An empty or missing database is an empty history.
            d.items = result.outcome === "ok" ? Logic.parseList(result.stdout) : [];
            if (d.previewId !== "" && !d.items.some(i => i.id === d.previewId))
                root.clearPreview();
        }
    }

    CommandRunner {
        id: previewer

        property bool image: false
        property string pending: ""

        label: "clipboard preview"
        timeoutMs: 10000
        maxOutputChars: 65536
        onFinished: result => {
            // A newer preview was asked while this one ran: run it now.
            if (result.outcome === "cancelled" && previewer.pending === d.previewId && d.previewId !== "") {
                previewer.run();
                return;
            }
            if (previewer.pending !== d.previewId || result.outcome !== "ok")
                return;
            if (previewer.image)
                d.previewImage = `file://${root.previewDir}/preview-${previewer.pending}`;
            else
                d.previewText = result.stdout.slice(0, Logic.MAX_PREVIEW_TEXT);
        }
    }

    CommandRunner {
        id: cleaner

        label: "clipboard preview cleanup"
        command: ["sh", "-c", 'rm -f "$1"/preview-*', "sh", root.previewDir]
        timeoutMs: 5000
    }

    CommandRunner {
        id: actor

        label: "clipboard"
        timeoutMs: 10000
        onFinished: result => {
            if (result.outcome !== "ok")
                console.warn(log, `${d.lastAction} failed (${result.outcome})`);
            if (d.lastAction !== "copy")
                root.refresh();
        }
    }

    CommandRunner {
        id: wiper

        label: "clipboard wipe"
        command: ["cliphist", "-db-path", root.db, "wipe"]
        timeoutMs: 10000
        onFinished: result => {
            console.info(log, `history cleared (${result.outcome})`);
            root.clearPreview();
            root.refresh();
        }
    }

    Connections {
        target: PanelService

        function onAnswered(id, accepted) {
            if (id !== d.pendingClear)
                return;
            d.pendingClear = 0;
            if (accepted)
                wiper.run();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.clipboard"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "clipboard"

        function refresh(): string {
            return root.refresh() ? "ok" : root.status;
        }

        function items(): string {
            return JSON.stringify(root.items);
        }

        function copy(id: string): string {
            const e = root.copy(id);
            return e === "" ? "ok" : e;
        }

        function remove(id: string): string {
            const e = root.remove(id);
            return e === "" ? "ok" : e;
        }

        function preview(id: string): string {
            root.preview(id);
            return "ok";
        }

        function previewState(): string {
            return JSON.stringify({ id: root.previewId, text: root.previewText, image: root.previewImage });
        }

        function clear(): string {
            const e = root.requestClear();
            return e === "" ? "ok" : e;
        }

        function status(): string {
            return JSON.stringify({ status: root.status, recorder: root.recorder, maxItems: root.maxItems, count: root.items.length });
        }
    }

    // Marks of watchers from an earlier run (never of the running ones).
    CommandRunner {
        id: oldMarks

        label: "clipboard marks cleanup"
        command: ["sh", "-c", 'rm -f "$1"/seen-*', "sh", root.previewDir]
        timeoutMs: 5000
        onFinished: tools.run()
    }

    Component.onCompleted: oldMarks.run()
}
