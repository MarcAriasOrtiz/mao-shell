pragma ComponentBehavior: Bound

import QtQuick
import "../dashboard"
import qs.services.audio
import qs.services.bluetooth
import qs.services.config
import qs.services.network
import qs.services.notifications
import qs.services.session
import qs.services.theme
import "controlLogic.js" as Logic

// The quick toggles of the Control Center (P5-026): Wi-Fi, Bluetooth, Do Not
// Disturb, keep awake, microphone mute and game mode (every animation off),
// each a large button that is filled while on. A toggle whose service or
// hardware is missing stays dimmed. States change only when the services
// report them. Six in a row when they fit, otherwise three per row.
// Keyboard: Tab between them, Space or Enter toggles.
Grid {
    id: root

    readonly property var toggles: Logic.toggles({
        wifi: {
            present: NetworkService.wifi !== null,
            enabled: NetworkService.wifi?.enabled ?? false,
            hardwareEnabled: NetworkService.wifi?.hardwareEnabled ?? false
        },
        bluetooth: {
            present: BluetoothService.adapter !== null,
            enabled: BluetoothService.adapter?.enabled ?? false,
            blocked: BluetoothService.adapter?.state === "blocked"
        },
        dnd: DoNotDisturbService.active,
        keepAwake: { available: IdleInhibitService.available, active: IdleInhibitService.active },
        mic: { present: AudioService.source !== null, muted: AudioService.source?.muted ?? false },
        animations: ThemeService.animations
    })
    readonly property real minimum: Math.round(ThemeService.textSize * 6.5)

    function toggle(id: string) {
        switch (id) {
        case "wifi":
            NetworkService.setWifiEnabled(!(NetworkService.wifi?.enabled ?? false));
            break;
        case "bluetooth":
            BluetoothService.setEnabled(!(BluetoothService.adapter?.enabled ?? false));
            break;
        case "dnd":
            if (DoNotDisturbService.active)
                DoNotDisturbService.turnOff();
            else
                DoNotDisturbService.turnOn();
            break;
        case "keepAwake":
            IdleInhibitService.toggle();
            break;
        case "mic":
            AudioService.toggleMute("source");
            break;
        case "game": {
            const error = ConfigService.set("accessibility.animations", !ThemeService.animations);
            if (error !== "")
                console.warn(log, `game mode: ${error}`);
            break;
        }
        }
    }

    LoggingCategory {
        id: log
        name: "mao.modules.control"
        defaultLogLevel: LoggingCategory.Info
    }

    columns: root.width >= root.minimum * 6 + root.spacing * 5 ? 6 : 3
    spacing: ThemeService.spacingSm

    Repeater {
        model: root.toggles

        TileButton {
            required property var modelData

            width: (root.width - root.spacing * (root.columns - 1)) / root.columns
            enabled: modelData.available
            icon: modelData.icon
            on: modelData.on
            text: TranslationService.tr(modelData.key)
            onClicked: root.toggle(modelData.id)
        }
    }
}
