import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.panels
import qs.components.text
import qs.services.theme

// Visual check for the core UI primitives (P1-006). Not part of the shell:
// loaded only as a development module, for example
//   scripts/run-nested.sh --dev-module tests/visual/ComponentPreview.qml
// The window background is `primary` so translucent surfaces are visible.
Scope {
    FloatingWindow {
        color: ThemeService.primary
        implicitWidth: 720
        implicitHeight: 460

        Surface {
            anchors.fill: parent
            anchors.margins: ThemeService.spacingXl
            radius: ThemeService.radiusLg

            Column {
                spacing: ThemeService.spacingLg

                Column {
                    spacing: ThemeService.spacingSm

                    TextLabel { size: "xl"; text: "mao-shell · core primitives" }
                    TextLabel { size: "lg"; text: "TextLabel size lg" }
                    TextLabel { text: "TextLabel size normal, tone normal" }
                    TextLabel { size: "sm"; tone: "muted"; text: "TextLabel size sm, tone muted" }
                    TextLabel { tone: "disabled"; text: "TextLabel tone disabled" }
                    TextLabel { mono: true; text: "mono 0123456789 · 11:11 · 100%" }
                    TextLabel {
                        width: 260
                        text: "A long label that is wider than its width elides on the right"
                    }
                }

                Row {
                    id: buttons

                    property int clicks: 0

                    spacing: ThemeService.spacingLg

                    ActionButton {
                        id: focused

                        objectName: "focusedButton"
                        text: "focused"
                        onClicked: buttons.clicks++
                        Component.onCompleted: focused.forceActiveFocus()
                    }
                    ActionButton { text: "normal"; onClicked: buttons.clicks++ }
                    ActionButton { text: "emphasized"; emphasized: true; onClicked: buttons.clicks++ }
                    ActionButton { text: "disabled"; enabled: false; onClicked: buttons.clicks++ }
                    ActionButton { text: "busy"; busy: true; onClicked: buttons.clicks++ }
                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        tone: "muted"
                        text: `clicks: ${buttons.clicks}`
                    }
                }

                Row {
                    spacing: ThemeService.spacingLg

                    Surface {
                        elevated: true
                        TextLabel { text: "elevated" }
                    }
                    Surface {
                        elevated: true
                        bordered: true
                        TextLabel { text: "elevated + bordered" }
                    }
                    Surface {
                        bordered: true
                        TextLabel { text: "bordered" }
                    }
                }
            }
        }
    }

    FloatingWindow {
        color: ThemeService.primary
        implicitWidth: 360
        implicitHeight: 160

        Surface {
            anchors.centerIn: parent
            translucent: true
            bordered: true

            Column {
                spacing: ThemeService.spacingSm

                TextLabel { size: "lg"; text: "translucent surface" }
                TextLabel { tone: "muted"; text: `surfaceOpacity ${ThemeService.surfaceOpacity}` }
            }
        }
    }
}
