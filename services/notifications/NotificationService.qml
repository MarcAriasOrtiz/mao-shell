pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import qs.core
import "notificationLogic.js" as Logic

// mao-shell's notification server, through Quickshell's NotificationServer
// (COMPONENT_SPECS.md §22). Event-driven; nothing is polled.
//
// Safety: the server owns org.freedesktop.Notifications on the session bus,
// and Quickshell takes the name over whenever it becomes free. So it is
// created only when
//   - the shell runs on a private session bus: MAO_SHELL_PRIVATE_BUS=1 and a
//     bus address different from MAO_SHELL_USER_BUS (run-nested.sh
//     --private-bus and the integration tests), and
//   - the bus says nobody owns the name (NameHasOwner, through busctl).
// Taking over from dunst in the real session is the production switch, which
// needs the user's authorization (§22.1); it is not implemented here.
//
//   - notifications: the active ones, oldest first: [{ id, appName, appIcon,
//     summary, body, urgency ("low", "normal", "critical"), actions:
//     [{ id, text }], expireTimeout, expiresInMs, resident, transient,
//     desktopEntry, image, time }]. image is Quickshell's image URL (from
//     the image hints, for example notify-send -i), or "". expireTimeout is the application's request in
//     ms (-1 default, 0 never); expiresInMs is what the server applies
//     (0: never): normal and low 5 s, critical 10 s by default.
//   - history: the last 100 notifications, newest first: { id, appName,
//     summary, body, urgency, time, read, closed } where closed is null while
//     active, else "expired", "dismissed" or "closed" (by the application).
//     unreadCount counts entries not yet marked read.
//   - Requests: dismiss(id), invokeAction(id, actionId), markAllRead(),
//     clearHistory(). Expiry pause on hover comes with the Phase 4 UI.
//
// Status: "disabled" (not on a private bus), "initializing" (checking the
// name), "busy" (another server owns the name: reported, never fought over),
// "ready", or "unavailable" (busctl missing, so the name cannot be checked).
//
// Bodies and summaries are never logged; only ids, application names and
// urgency.
//
// IPC: `qs ipc call notifications snapshot` (JSON), `dismiss <id>`,
// `invokeAction <id> <action>`, `markAllRead`, `clearHistory`.
Singleton {
    id: root

    readonly property bool isolated: Logic.isolated(Quickshell.env("MAO_SHELL_PRIVATE_BUS") ?? "",
        Quickshell.env("DBUS_SESSION_BUS_ADDRESS") ?? "", Quickshell.env("MAO_SHELL_USER_BUS") ?? "")
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property bool available: root.status === "ready"

    readonly property var notifications: d.server ? d.active() : []
    readonly property var history: d.history
    readonly property int unreadCount: d.history.filter(e => !e.read).length

    function dismiss(id: int): bool {
        const n = d.find(id);
        if (n === null) {
            console.info(log, `dismiss: no active notification ${id}`);
            return false;
        }
        n.dismiss();
        return true;
    }

    function invokeAction(id: int, actionId: string): bool {
        const n = d.find(id);
        const action = n ? Array.from(n.actions).find(a => a.identifier === actionId) ?? null : null;
        if (action === null) {
            console.info(log, `invokeAction: no action "${actionId}" on notification ${id}`);
            return false;
        }
        action.invoke();
        console.debug(log, `action invoked on notification ${id}`);
        return true;
    }

    function markAllRead() {
        d.history = d.history.map(e => e.read ? e : Object.assign({}, e, { read: true }));
    }

    function clearHistory() {
        d.history = [];
    }

    // The server's notification model is an UntypedObjectModel, opaque to the
    // linter.
    // qmllint disable missing-property
    QtObject {
        id: d

        property string status: root.isolated ? "initializing" : "disabled"
        property string errorString: root.isolated ? "" : "the notification server runs only on a private session bus until the production switch"
        property bool serve: false
        // The loaded NotificationServer, or null.
        readonly property var server: loader.item
        property var history: []
        // id -> time received (ms since the epoch).
        property var times: ({})

        function find(id: int): Notification {
            return d.server ? d.server.trackedNotifications.values.find(n => n.id === id) ?? null : null;
        }

        function plain(n: Notification): var {
            const urgency = Logic.urgencyName(n.urgency);
            return {
                id: n.id,
                appName: n.appName,
                appIcon: n.appIcon,
                summary: n.summary,
                body: n.body,
                urgency: urgency,
                actions: Array.from(n.actions).map(a => ({ id: a.identifier, text: a.text })),
                expireTimeout: n.expireTimeout,
                expiresInMs: Logic.expiryMs(n.expireTimeout, urgency),
                resident: n.resident,
                transient: n.transient,
                desktopEntry: n.desktopEntry,
                image: n.image,
                time: d.times[n.id] ?? 0
            };
        }

        function active(): var {
            return d.server.trackedNotifications.values.map(n => d.plain(n));
        }

        function remember(n: Notification) {
            const p = d.plain(n);
            d.history = Logic.record(d.history, {
                id: p.id,
                appName: p.appName,
                summary: p.summary,
                body: p.body,
                urgency: p.urgency,
                time: p.time
            }, Logic.HISTORY_SIZE);
        }
    }
    // qmllint enable missing-property

    // Checks that nobody owns the name before creating the server. An owner
    // is looked up only to name it in the report.
    CommandRunner {
        id: ownerCheck

        label: "busctl"
        command: ["busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
            "org.freedesktop.DBus", "NameHasOwner", "s", Logic.NAME]
        timeoutMs: 5000
        onFinished: result => {
            const owned = Logic.parseHasOwner(result.stdout);
            if (result.outcome !== "ok" || owned === null) {
                d.errorString = `could not check ${Logic.NAME} (${result.outcome})`;
                d.status = "unavailable";
                console.warn(log, d.errorString);
            } else if (owned) {
                d.errorString = `${Logic.NAME} is already owned`;
                d.status = "busy";
                ownerName.run();
            } else {
                d.serve = true;
            }
        }
        onStatusChanged: {
            if (ownerCheck.status === "unavailable") {
                d.errorString = "busctl is not available, so the bus name cannot be checked";
                d.status = "unavailable";
                console.warn(log, d.errorString);
            }
        }
    }

    CommandRunner {
        id: ownerName

        label: "busctl"
        command: ["busctl", "--user", "status", Logic.NAME]
        timeoutMs: 5000
        onFinished: result => {
            const owner = result.outcome === "ok" ? Logic.ownerName(result.stdout) : "";
            if (owner !== "")
                d.errorString = `${Logic.NAME} is already owned by ${owner}`;
            console.warn(log, `${d.errorString}; not starting the server`);
        }
    }

    LazyLoader {
        id: loader

        active: d.serve

        NotificationServer {
            keepOnReload: true
            actionsSupported: true
            bodySupported: true
            persistenceSupported: true

            onNotification: notification => {
                notification.tracked = true;
                const times = Object.assign({}, d.times);
                times[notification.id] = Date.now();
                d.times = times;
                d.remember(notification);
                console.info(log, `notification ${notification.id} from "${notification.appName}" (${Logic.urgencyName(notification.urgency)})`);
            }

            Component.onCompleted: {
                d.status = "ready";
                console.info(log, `serving ${Logic.NAME} on the private bus`);
            }
        }
    }

    // One expiry timer per active notification. Replacing a notification
    // (same id) restarts its timer and updates its history entry.
    Instantiator {
        model: d.server ? d.server.trackedNotifications : null

        delegate: Timer {
            id: expiry

            required property Notification modelData
            readonly property int notificationId: expiry.modelData.id

            interval: Math.max(1, Logic.expiryMs(expiry.modelData.expireTimeout, Logic.urgencyName(expiry.modelData.urgency)))
            running: Logic.expiryMs(expiry.modelData.expireTimeout, Logic.urgencyName(expiry.modelData.urgency)) > 0
            onTriggered: expiry.modelData.expire()

            property Connections updates: Connections {
                target: expiry.modelData

                function onSummaryChanged() {
                    expiry.replaced();
                }

                function onBodyChanged() {
                    expiry.replaced();
                }

                function onExpireTimeoutChanged() {
                    expiry.replaced();
                }

                function onClosed(reason) {
                    d.history = Logic.close(d.history, expiry.notificationId, Logic.closeReasonName(reason));
                    console.info(log, `notification ${expiry.notificationId} ${Logic.closeReasonName(reason)}`);
                }
            }

            function replaced() {
                d.remember(expiry.modelData);
                if (expiry.running)
                    expiry.restart();
                console.debug(log, `notification ${expiry.notificationId} replaced`);
            }
        }
    }

    Component.onCompleted: {
        if (root.isolated)
            ownerCheck.run();
        else
            console.info(log, "not on a private bus: notification server disabled");
    }

    LoggingCategory {
        id: log
        name: "mao.services.notifications"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "notifications"

        function snapshot(): string {
            return JSON.stringify({
                status: root.status,
                errorString: root.errorString,
                notifications: root.notifications,
                history: root.history,
                unreadCount: root.unreadCount
            });
        }

        function dismiss(id: int): string {
            return root.dismiss(id) ? "ok" : "error: no such notification";
        }

        function invokeAction(id: int, action: string): string {
            return root.invokeAction(id, action) ? "ok" : "error: no such action";
        }

        function markAllRead(): string {
            root.markAllRead();
            return "ok";
        }

        function clearHistory(): string {
            root.clearHistory();
            return "ok";
        }
    }
}
