import Quickshell
import Quickshell.Services.Notifications
import QtQuick

// Test module for the private session bus (P3-001). It claims a real bus name,
// org.freedesktop.Notifications, through Quickshell's NotificationServer, so
// run-nested.sh --private-bus can check that the name stays off the user's
// session bus.
//
// Safety: it claims the name only when run-nested.sh says the bus is private
// (MAO_SHELL_PRIVATE_BUS=1) and the shell's bus address differs from the user's
// (MAO_SHELL_USER_BUS). Otherwise it logs and does nothing, so it can never
// compete with the user's notification daemon.
//   scripts/run-nested.sh --check 5 --private-bus --dev-module tests/modules/BusNameProbe.qml
Scope {
    id: root

    property var screenScope: null

    readonly property string ownBus: Quickshell.env("DBUS_SESSION_BUS_ADDRESS") ?? ""
    readonly property string userBus: Quickshell.env("MAO_SHELL_USER_BUS") ?? ""
    readonly property bool isolated: Quickshell.env("MAO_SHELL_PRIVATE_BUS") === "1"
        && root.ownBus !== "" && root.userBus !== "" && root.ownBus !== root.userBus

    LazyLoader {
        active: root.isolated

        NotificationServer {
            onNotification: notification => notification.expire()
        }
    }

    LoggingCategory {
        id: log
        name: "mao.tests.busprobe"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: console.info(log, root.isolated
        ? "private bus: claiming org.freedesktop.Notifications"
        : "not on a private bus: no bus name claimed")
}
