import QtQuick
import qs.services.audio
import qs.services.bluetooth
import qs.services.config
import qs.services.network
import qs.services.notifications
import qs.services.session
import qs.services.theme
import "controlLogic.js" as Logic

// The state of the Control Center's toggles (P5-026) and the requests that
// change them: Wi-Fi, Bluetooth, Do Not Disturb, keep awake, microphone mute
// and game mode (every animation off). Only reads and asks the services;
// what is shown changes when they report it.
//
// Properties: list (controlLogic.toggles). Method: toggle(id).
QtObject {
    id: root

    readonly property var list: Logic.toggles({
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

    property LoggingCategory log: LoggingCategory {
        name: "mao.modules.control"
        defaultLogLevel: LoggingCategory.Info
    }

    function find(id: string): var {
        return root.list.find(t => t.id === id) ?? null;
    }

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
                console.warn(root.log, `game mode: ${error}`);
            break;
        }
        default:
            console.warn(root.log, `unknown toggle "${id}"`);
        }
    }
}
