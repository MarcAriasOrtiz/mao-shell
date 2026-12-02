pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.hyprland
import qs.services.panels
import "sessionLogic.js" as Logic

// Suspend, log out, reboot and shutdown (COMPONENT_SPECS.md §18). logind does
// the power actions, called with busctl as the user; Hyprland ends the session.
//
//   - actions: [{ name, icon, available }] in display order.
//   - request(name): the only way to act. Suspend runs directly; the others
//     first ask through PanelService.confirm. False when refused.
//   - busy: the action running, or "". error: translation key of the last
//     failure, "" after the next request or clearError().
//   - refresh(): asks logind again what it allows.
// Signal: done(name) - logind or Hyprland accepted the action.
//
// Lock screen is not offered until an integration exists (Phase 5).
//
// With MAO_SHELL_SESSION_DRY_RUN=1 (set by run-nested.sh, where logind is the
// real one) actions are only logged.
//
// IPC: `qs ipc call session request <name>` (asks like the menu; a confirmation
// cannot be accepted by IPC) and `status`.
Singleton {
    id: root

    readonly property bool dryRun: (Quickshell.env("MAO_SHELL_SESSION_DRY_RUN") || "") === "1"
    readonly property string status: d.checked >= 3 ? "ready" : "initializing"
    readonly property string errorString: ""
    readonly property string busy: d.busy
    readonly property string error: d.error
    readonly property var actions: Logic.NAMES.map(name => ({
        name: name,
        icon: Logic.ACTIONS[name].icon,
        available: name === "logout" ? HyprlandService.available : d.can[name] === true
    }))

    signal done(name: string)

    function request(name: string): bool {
        if (!Logic.isAction(name) || d.busy !== "" || !root.actions.find(a => a.name === name).available) {
            console.warn(log, `request refused: "${name}"`);
            return false;
        }
        d.error = "";
        if (!Logic.ACTIONS[name].confirm) {
            d.run(name);
            return true;
        }
        const id = PanelService.confirm({
            title: TranslationService.tr(`session.${name}.title`),
            message: TranslationService.tr("session.unsaved"),
            confirmText: TranslationService.tr(`session.${name}`),
            icon: Logic.ACTIONS[name].icon,
            destructive: true
        });
        if (id === 0)
            return false;
        d.pendingId = id;
        d.pendingName = name;
        return true;
    }

    function clearError() {
        d.error = "";
    }

    function refresh() {
        for (const runner of [canSuspend, canReboot, canShutdown])
            runner.run();
    }

    QtObject {
        id: d

        property var can: ({})
        property int checked: 0
        property string busy: ""
        property string error: ""
        property int pendingId: 0
        property string pendingName: ""

        function setCan(name: string, result: var) {
            const allowed = result.outcome === "ok" && Logic.parseCan(result.stdout);
            // Unchanged answers must not rebuild the menu and lose its focus.
            if (d.can[name] === allowed)
                return;
            const next = Object.assign({}, d.can);
            next[name] = allowed;
            d.can = next;
            d.checked = Object.keys(next).length;
        }

        function run(name: string) {
            console.info(log, `${name}${root.dryRun ? " (dry run, not executed)" : ""}`);
            if (root.dryRun) {
                root.done(name);
            } else if (name === "logout") {
                if (HyprlandService.exitSession())
                    root.done(name);
                else
                    d.error = "session.error.failed";
            } else {
                d.busy = name;
                action.command = Logic.actionCommand(name);
                if (!action.run() && action.status !== "running")
                    d.failIfStopped();
            }
        }

        // A missing busctl never reaches onFinished.
        function failIfStopped() {
            if (d.busy === "" || (action.status !== "unavailable" && action.status !== "error"))
                return;
            d.busy = "";
            d.error = "session.error.failed";
        }
    }

    Connections {
        target: PanelService

        function onAnswered(id, accepted) {
            if (d.pendingId === 0 || id !== d.pendingId)
                return;
            const name = d.pendingName;
            d.pendingId = 0;
            d.pendingName = "";
            if (accepted)
                d.run(name);
        }
    }

    CommandRunner {
        id: action

        label: "session action"
        timeoutMs: 65000
        onStatusChanged: d.failIfStopped()
        onFinished: result => {
            const name = d.busy;
            d.busy = "";
            if (result.outcome === "ok")
                root.done(name);
            else
                d.error = Logic.errorKey(result.outcome, result.stderr);
        }
    }

    component CanRunner: CommandRunner {
        id: canRunner

        required property string actionName

        label: `can ${canRunner.actionName}`
        command: Logic.canCommand(canRunner.actionName)
        timeoutMs: 10000
        onFinished: result => d.setCan(canRunner.actionName, result)
        onStatusChanged: {
            if (canRunner.status === "unavailable")
                d.setCan(canRunner.actionName, { outcome: "failed", stdout: "" });
        }
    }

    CanRunner { id: canSuspend; actionName: "suspend" }
    CanRunner { id: canReboot; actionName: "reboot" }
    CanRunner { id: canShutdown; actionName: "shutdown" }

    LoggingCategory {
        id: log
        name: "mao.services.session"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "session"

        function request(name: string): string {
            return root.request(name) ? "ok" : "error: refused";
        }

        function status(): string {
            return JSON.stringify({
                status: root.status,
                dryRun: root.dryRun,
                busy: root.busy,
                error: root.error,
                available: root.actions.filter(a => a.available).map(a => a.name)
            });
        }
    }

    Component.onCompleted: root.refresh()
}
