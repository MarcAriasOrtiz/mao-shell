import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.theme

// Test widget (P2-008): a label whose pinned panel holds three buttons, to
// check keyboard focus inside panels (Tab order, visible focus, Escape).
// Loaded only as the development widget (MAO_SHELL_DEV_WIDGET).
TextLabel {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null
    property bool panelOnHover: false

    property Component panel: Component {
        Column {
            spacing: ThemeService.spacingSm

            TextLabel {
                text: "keyboard test panel"
            }

            Row {
                spacing: ThemeService.spacingSm

                ActionButton { objectName: "first"; text: "first" }
                ActionButton { objectName: "second"; text: "second" }
                ActionButton { objectName: "third"; text: "third" }
            }
        }
    }

    text: "keys"
    size: "sm"
}
