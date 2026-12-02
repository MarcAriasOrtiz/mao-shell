pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.layouts
import qs.components.panels
import qs.components.text
import qs.services.panels
import qs.services.theme

// Visual check of surfaces (P4-003). Development module:
//   scripts/run-nested.sh --temp-config --dev-module tests/visual/SurfacesPreview.qml
// A small window has buttons to open them; `qs ipc call surfaces
// confirm|confirmSafe|last` asks for a confirmation and prints the answers.
Scope {
    id: root

    property string last: ""
    property real volume: 0.4

    function ask(destructive: bool): int {
        return PanelService.confirm({
            title: destructive ? "Apagar el equipo" : "Aplicar los cambios",
            message: "Esto es una prueba: no pasa nada en ninguno de los dos casos.",
            confirmText: destructive ? "Apagar" : "Aplicar",
            icon: destructive ? "power" : "info",
            destructive: destructive
        });
    }

    Connections {
        target: PanelService

        function onAnswered(id, accepted) {
            root.last += `${id}:${accepted} `;
        }
    }

    IpcHandler {
        target: "surfaces"

        function confirm(): int {
            return root.ask(true);
        }

        function confirmSafe(): int {
            return root.ask(false);
        }

        function last(): string {
            return root.last.trim();
        }
    }

    FloatingWindow {
        color: ThemeService.surface
        implicitWidth: 420
        implicitHeight: 260

        Column {
            anchors.centerIn: parent
            spacing: ThemeService.spacingMd

            ActionButton { text: "Panel lateral"; onClicked: PanelService.toggle("preview-lateral", "") }
            ActionButton { text: "Overlay"; onClicked: PanelService.toggle("preview-overlay", "") }
            ActionButton { text: "Confirmación destructiva"; destructive: true; onClicked: root.ask(true) }
            TextLabel { text: `Respuestas: ${root.last}` }
        }
    }

    OverlayHost {
        name: "preview-overlay"

        Component {
            FocusScope {
                Surface {
                    anchors.centerIn: parent
                    width: 520
                    height: 260
                    bordered: true
                    radius: ThemeService.radiusLg
                    padding: ThemeService.spacingXl

                    MouseArea {
                        anchors.fill: parent
                    }

                    Column {
                        spacing: ThemeService.spacingMd

                        TextLabel { text: "Overlay"; size: "xl" }
                        ActionButton { text: "Abrir panel lateral"; focus: true; onClicked: PanelService.open("preview-lateral", PanelService.activeScreen, "pinned") }
                        ActionButton { text: "Confirmación"; onClicked: root.ask(true) }
                    }
                }
            }
        }
    }

    component ViewContent: Column {
        id: viewContent

        property string title: ""

        spacing: ThemeService.spacingMd

        TextLabel { text: viewContent.title; size: "xl" }
        Slider { width: 260; value: root.volume; label: "volumen"; onRequested: v => root.volume = v }
        Row {
            spacing: ThemeService.spacingMd

            ActionButton { text: "Wi-Fi"; onClicked: PanelService.openSubpanel("wifi") }
            ActionButton { text: "Bluetooth"; onClicked: PanelService.openSubpanel("bluetooth") }
            ActionButton { text: "Audio"; onClicked: PanelService.openSubpanel("audio") }
            ActionButton { text: "Apagar…"; destructive: true; onClicked: root.ask(true) }
        }
        ScrollList {
            width: 420
            height: 320
            label: "lista"
            model: 40
            delegate: TextLabel {
                required property int index

                width: ListView.view.width
                height: 32
                leftPadding: ThemeService.spacingMd
                verticalAlignment: Text.AlignVCenter
                text: `Elemento ${index + 1}`
            }
        }
    }

    component SubContent: Column {
        spacing: ThemeService.spacingMd

        ActionButton { text: "Abrir Audio"; onClicked: PanelService.openSubpanel("audio") }
        ActionButton { text: "Abrir Bluetooth"; onClicked: PanelService.openSubpanel("bluetooth") }
    }

    LateralPanel {
        name: "preview-lateral"
        views: [
            { name: "dashboard", icon: "dashboard", text: "Panel", component: dashboardView },
            { name: "control", icon: "settings", text: "Control", component: controlView }
        ]
        subpanels: ({
            wifi: { title: "Wi-Fi", component: subView },
            bluetooth: { title: "Bluetooth", component: subView },
            audio: { title: "Audio", component: subView }
        })
    }

    Component {
        id: dashboardView

        ViewContent { title: "Panel general" }
    }

    Component {
        id: controlView

        ViewContent { title: "Centro de control" }
    }

    Component {
        id: subView

        SubContent {}
    }
}
