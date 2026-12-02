pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.layouts
import qs.components.panels
import qs.components.text
import qs.services.theme
import "../../components/icons/iconLogic.js" as Icons

// Visual check of icons and controls (P4-002). Development module:
//   scripts/run-nested.sh --dev-module tests/visual/ControlsPreview.qml
// "Late" controls confirm a request after 1 s, as a slow service would; the
// "refused" ones never do. `qs ipc call controls focus <n>` moves the focus and
// `state` prints values.
Scope {
    id: root

    property real volume: 0.35
    property real late: 0.6
    property bool on: true
    property bool lateOn: false
    property string last: ""

    Timer {
        id: confirm

        property real value: 0

        interval: 1000
        onTriggered: root.late = confirm.value
    }

    Timer {
        id: confirmToggle

        interval: 1000
        onTriggered: root.lateOn = !root.lateOn
    }

    FloatingWindow {
        id: window

        color: ThemeService.surface
        implicitWidth: 1200
        implicitHeight: 860

        Surface {
            anchors.fill: parent
            padding: ThemeService.spacingXl

            Column {
                spacing: ThemeService.spacingLg

                Grid {
                    columns: 17
                    columnSpacing: ThemeService.spacingSm
                    rowSpacing: ThemeService.spacing

                    Repeater {
                        model: Icons.NAMES

                        Column {
                            id: cell

                            required property string modelData

                            width: 62

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: cell.modelData
                                size: "lg"
                            }
                            TextLabel {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                size: "sm"
                                tone: "muted"
                                text: cell.modelData
                            }
                        }
                    }
                }

                Row {
                    spacing: ThemeService.spacingLg

                    Repeater {
                        model: ["normal", "muted", "primary", "accent", "success", "warning", "error", "disabled"]

                        Icon {
                            required property string modelData

                            name: modelData === "success" ? "check" : Icons.isName(modelData) ? modelData : "bell"
                            size: "lg"
                            tone: modelData
                        }
                    }
                }

                Row {
                    spacing: ThemeService.spacingXl

                    Column {
                        spacing: ThemeService.spacingMd

                        Toggle { objectName: "c0"; id: first; text: "on"; checked: root.on; onRequested: v => root.on = v }
                        Toggle { text: "late"; checked: root.lateOn; busy: confirmToggle.running; onRequested: confirmToggle.start() }
                        Toggle { text: "refused"; checked: false }
                        Toggle { text: "busy"; busy: true }
                        Toggle { text: "disabled"; checked: true; enabled: false }
                    }

                    Column {
                        spacing: ThemeService.spacingMd

                        Slider { id: slider; label: "volume"; value: root.volume; onRequested: v => root.volume = v }
                        Slider { label: "late"; value: root.late; onRequested: v => { confirm.value = v; confirm.restart(); } }
                        Slider { label: "refused"; value: 0.8 }
                        Slider { label: "disabled"; value: 0.5; enabled: false }
                    }

                    Dial {
                        id: dial

                        label: "volume"
                        value: root.volume
                        onRequested: v => root.volume = v

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: root.volume === 0 ? "volume-muted" : root.volume < 0.5 ? "volume-low" : "volume"
                        }
                    }

                    Column {
                        spacing: ThemeService.spacingMd

                        TextField { id: field; placeholder: "Buscar"; icon: "search"; onAccepted: root.last = `accepted ${field.text}` }
                        TextField { text: "secreto"; secret: true; label: "password" }
                        TextField { text: "valor"; error: "Valor no válido" }
                        TextField { text: "disabled"; enabled: false }
                    }

                    ScrollList {
                        id: list

                        width: 200
                        height: 200
                        label: "list"
                        model: 40
                        delegate: Item {
                            id: row

                            required property int index

                            width: ListView.view.width
                            height: 32

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                x: ThemeService.spacing
                                spacing: ThemeService.spacing

                                Icon { name: "file"; size: "sm" }
                                TextLabel { text: `row ${row.index}` }
                            }
                        }
                        onActivated: i => root.last = `row ${i}`
                    }

                    ScrollList {
                        width: 120
                        height: 100
                        model: 0
                        emptyText: "Sin resultados"
                    }
                }

                Row {
                    spacing: ThemeService.spacingLg

                    ActionButton { text: "button" }
                    TextLabel { tone: "muted"; text: `last: ${root.last}` }
                }
            }
        }
    }

    IpcHandler {
        target: "controls"

        function focus(index: int): void {
            [first, slider, dial, field, list][index]?.forceActiveFocus();
        }

        function state(): string {
            return JSON.stringify({ on: root.on, volume: root.volume, late: root.late, row: list.currentIndex, text: field.text, last: root.last });
        }
    }
}
