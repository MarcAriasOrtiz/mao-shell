pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import QtQuick
import qs.core
import qs.services.config
import "trayLogic.js" as Logic

// System tray items (StatusNotifierItem) through Quickshell's SystemTray
// (COMPONENT_SPECS.md §23). Event-driven; nothing is polled.
//
// Safety: Quickshell's tray registers its own org.kde.StatusNotifierWatcher
// when nobody owns that name, and otherwise joins the existing watcher as a
// host (it never takes the name over). So the tray is started
//   - on a private session bus (MAO_SHELL_PRIVATE_BUS=1 and a bus different
//     from MAO_SHELL_USER_BUS: run-nested.sh --private-bus and the tests), or
//   - on any other bus only when a watcher already owns the name, so mao-shell
//     is only a host there.
// Becoming the watcher of the real session is part of the production switch
// and needs the user's authorization; it is not implemented here. The owner is
// checked once at startup.
//
//   - items: [{ key, id, title, status ("passive", "active",
//     "needsAttention"), category, icon, tooltipTitle, tooltipDescription,
//     hasMenu, onlyMenu, shown }] in the watcher's order. key is the
//     application id, with "#2"... for repeated ids; id is the application id,
//     which tray.hidden uses. icon is an image URL, or "". Texts are cleaned
//     and bounded; tooltip markup is removed. shown is false for items hidden
//     by the user (tray.hidden) and for passive ones unless tray.showPassive.
//   - Requests: activate(key) (primary action), secondaryActivate(key),
//     scroll(key, delta, horizontal), menu(key) (the menu handle for a
//     QsMenuOpener, or null), setHidden(id, hide). They return whether the
//     request was sent; the item's state changes only when it reports it.
//   - entries(opener): plain summaries (trayLogic.entrySummary) of the entries
//     a QsMenuOpener has loaded.
//
// Status: "disabled"/"initializing" while checking the watcher, "ready",
// "noWatcher" (not on a private bus and no watcher to join), or "unavailable"
// (busctl missing, so the name cannot be checked).
//
// Titles and tooltips are never logged; only ids.
//
// IPC: `qs ipc call tray snapshot` (JSON), `activate <key>`,
// `secondaryActivate <key>`, `scroll <key> <delta> <horizontal>`,
// `setHidden <id> <true|false>`, `menu <key>` (JSON entries; loads them, so ask
// again until they appear), `submenu <index>` (of the last `menu`),
// `trigger <index>` and `triggerSubmenu <index>`.
Singleton {
    id: root

    readonly property bool isolated: Logic.isolated(Quickshell.env("MAO_SHELL_PRIVATE_BUS") ?? "",
        Quickshell.env("DBUS_SESSION_BUS_ADDRESS") ?? "", Quickshell.env("MAO_SHELL_USER_BUS") ?? "")
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property bool available: root.status === "ready"

    readonly property var hidden: ConfigService.values.tray?.hidden ?? []
    readonly property bool showPassive: ConfigService.values.tray?.showPassive ?? false

    // Quickshell's items. SystemTray.items is an UntypedObjectModel, opaque to
    // the linter, and so is the loader's item.
    // qmllint disable missing-property
    readonly property var sources: loader.item?.items ?? []
    // qmllint enable missing-property
    readonly property var keys: Logic.keys(root.sources.map(s => s.id))
    readonly property var items: root.sources.map((s, i) => d.summary(s, root.keys[i]))

    function activate(key: string): bool {
        return d.request(key, "activate", s => s.activate());
    }

    function secondaryActivate(key: string): bool {
        return d.request(key, "secondaryActivate", s => s.secondaryActivate());
    }

    function scroll(key: string, delta: int, horizontal: bool): bool {
        if (delta === 0)
            return false;
        return d.request(key, "scroll", s => s.scroll(delta, horizontal));
    }

    function menu(key: string): var {
        const s = d.find(key);
        return s !== null && s.hasMenu ? s.menu : null;
    }

    function setHidden(id: string, hide: bool): string {
        const next = Logic.withHidden(root.hidden, id, hide);
        if (next === null)
            return "invalid id";
        console.info(log, `${hide ? "hide" : "show"} ${id}`);
        return ConfigService.set("tray.hidden", next);
    }

    // qmllint disable missing-property
    function entries(opener: QsMenuOpener): var {
        return (opener?.children?.values ?? []).map(e => Logic.entrySummary(e));
    }
    // qmllint enable missing-property

    QtObject {
        id: d

        property string status: root.isolated ? "ready" : "initializing"
        property string errorString: ""
        property bool host: root.isolated

        function find(key: string): var {
            const i = root.keys.indexOf(key);
            return i < 0 ? null : root.sources[i];
        }

        function request(key: string, what: string, send: var): bool {
            const s = d.find(key);
            if (s === null) {
                console.info(log, `${what}: no item "${key}"`);
                return false;
            }
            send(s);
            console.debug(log, `${what} request to ${key}`);
            return true;
        }

        // qmllint disable missing-property
        function summary(s: var, key: string): var {
            const item = {
                key: key,
                id: Logic.clean(s.id, 100),
                title: Logic.clean(s.title),
                status: Logic.statusName(s.status),
                category: Logic.categoryName(s.category),
                icon: Logic.iconSource(s.icon),
                tooltipTitle: Logic.clean(s.tooltipTitle),
                tooltipDescription: Logic.clean(s.tooltipDescription, 400),
                hasMenu: !!s.hasMenu,
                onlyMenu: !!s.onlyMenu
            };
            item.shown = Logic.shown(item, root.hidden, root.showPassive);
            return item;
        }
        // qmllint enable missing-property
    }

    LazyLoader {
        id: loader

        active: d.host

        QtObject {
            // qmllint disable missing-property
            readonly property var items: SystemTray.items.values
            // qmllint enable missing-property

            Component.onCompleted: console.info(log, root.isolated ? "tray started on the private bus" : `joined the existing ${Logic.WATCHER}`)
        }
    }

    // Outside a private bus: join only an existing watcher.
    CommandRunner {
        id: ownerCheck

        label: "busctl"
        command: ["busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
            "org.freedesktop.DBus", "NameHasOwner", "s", Logic.WATCHER]
        timeoutMs: 5000
        onFinished: result => {
            const owned = Logic.parseHasOwner(result.stdout);
            if (result.outcome !== "ok" || owned === null) {
                d.errorString = `could not check ${Logic.WATCHER} (${result.outcome})`;
                d.status = "unavailable";
                console.warn(log, d.errorString);
            } else if (owned) {
                d.host = true;
                d.status = "ready";
            } else {
                d.errorString = `no ${Logic.WATCHER} on the session bus; mao-shell becomes one only on a private bus until the production switch`;
                d.status = "noWatcher";
                console.info(log, d.errorString);
            }
        }
        onStatusChanged: {
            if (ownerCheck.status === "unavailable") {
                d.errorString = "busctl is not available, so the watcher cannot be checked";
                d.status = "unavailable";
                console.warn(log, d.errorString);
            }
        }
    }

    // What the IPC menu commands have loaded.
    QsMenuOpener {
        id: ipcMenu
    }

    QsMenuOpener {
        id: ipcSubmenu
    }

    LoggingCategory {
        id: log
        name: "mao.services.tray"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "tray"

        function snapshot(): string {
            return JSON.stringify({ status: root.status, errorString: root.errorString, items: root.items });
        }

        function activate(key: string): string {
            return root.activate(key) ? "ok" : "error: request refused";
        }

        function secondaryActivate(key: string): string {
            return root.secondaryActivate(key) ? "ok" : "error: request refused";
        }

        function scroll(key: string, delta: int, horizontal: bool): string {
            return root.scroll(key, delta, horizontal) ? "ok" : "error: request refused";
        }

        function setHidden(id: string, hide: bool): string {
            const error = root.setHidden(id, hide);
            return error === "" ? "ok" : `error: ${error}`;
        }

        function menu(key: string): string {
            const handle = root.menu(key);
            if (handle === null)
                return "error: no menu";
            ipcMenu.menu = handle;
            return JSON.stringify(root.entries(ipcMenu));
        }

        // qmllint disable missing-property
        function submenu(index: int): string {
            const entry = ipcMenu.children.values[index] ?? null;
            if (entry === null || !entry.hasChildren)
                return "error: no submenu";
            ipcSubmenu.menu = entry;
            return JSON.stringify(root.entries(ipcSubmenu));
        }

        function trigger(index: int): string {
            const entry = ipcMenu.children.values[index] ?? null;
            if (entry === null || entry.isSeparator || !entry.enabled || entry.hasChildren)
                return "error: request refused";
            entry.triggered();
            return "ok";
        }

        function triggerSubmenu(index: int): string {
            const entry = ipcSubmenu.children.values[index] ?? null;
            if (entry === null || entry.isSeparator || !entry.enabled || entry.hasChildren)
                return "error: request refused";
            entry.triggered();
            return "ok";
        }
        // qmllint enable missing-property
    }

    Component.onCompleted: {
        if (!root.isolated)
            ownerCheck.run();
    }
}
