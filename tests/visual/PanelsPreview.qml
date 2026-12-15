pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import qs.services.theme
import qs.services.tray
import "../../modules/bar/widgets"

// Visual check of the bar widgets' panels side by side, for the P5-012
// design pass. Not part of the shell: a development module, for example
//   scripts/run-nested.sh --temp-config --fake-media --fake-bluetooth \
//       --fake-network --fake-tray --fake-weather --fake-updates \
//       --dev-module tests/visual/PanelsPreview.qml
// Each panel comes from a hidden instance of its widget (its `panel`
// component), drawn on the bar's panel colour. The media and notification
// panels are left out: already reviewed (TASKS.md P5-012).
Scope {
    id: root

    // Hidden widgets, only for their panels and the state they pass in.
    Item {
        visible: false

        Audio { id: audio }
        Bluetooth { id: bluetooth }
        Network { id: network }
        Performance { id: performance }
        Updates { id: updates }
        Clock { id: clock; settings: ({ format: "HH:mm" }) }
        Weather { id: weather }
        Timer { id: timer }
        ClipboardButton { id: clipboard }
        Screenshot { id: screenshot }
        OpenApps { id: openApps }
        AppMenu { id: appMenu }
        Tray {
            id: tray

            menuKey: TrayService.items.find(i => i.hasMenu)?.key ?? TrayService.items[0]?.key ?? ""
        }
    }

    readonly property var entries: [
        { title: "Audio", widget: audio },
        { title: "Bluetooth", widget: bluetooth },
        { title: "Red", widget: network },
        { title: "Rendimiento", widget: performance },
        { title: "Actualizaciones", widget: updates },
        { title: "Reloj / calendario", widget: clock },
        { title: "Tiempo", widget: weather },
        { title: "Temporizador", widget: timer },
        { title: "Portapapeles", widget: clipboard },
        { title: "Captura de pantalla", widget: screenshot },
        { title: "Apps abiertas", widget: openApps },
        { title: "Menú de apps (favoritas)", widget: appMenu },
        { title: "Bandeja (menú)", widget: tray }
    ]

    FloatingWindow {
        title: "mao-shell · paneles de widgets"
        color: ThemeService.primary
        implicitWidth: 1600
        implicitHeight: 1000

        Flickable {
            anchors.fill: parent
            anchors.margins: ThemeService.spacingXl
            contentWidth: width
            contentHeight: flow.height
            clip: true

            Flow {
                id: flow

                width: parent.width
                spacing: ThemeService.spacingXl

                Repeater {
                    model: root.entries

                    Column {
                        id: cell

                        required property var modelData

                        spacing: ThemeService.spacingSm

                        TextLabel {
                            font.bold: true
                            color: ThemeService.text
                            style: Text.Outline
                            styleColor: ThemeService.surface
                            text: cell.modelData.title
                        }

                        // The bar's panel colour and its padding (PanelHost).
                        Rectangle {
                            width: Math.max(160, content.width + 2 * ThemeService.spacingLg)
                            height: Math.max(60, content.height + 2 * ThemeService.spacingLg)
                            radius: ThemeService.radiusLg
                            color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, ThemeService.surfaceOpacity)

                            Loader {
                                id: content

                                x: ThemeService.spacingLg
                                y: ThemeService.spacingLg
                                sourceComponent: cell.modelData.widget.panel
                            }
                        }
                    }
                }
            }
        }
    }
}
