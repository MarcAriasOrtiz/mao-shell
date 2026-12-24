pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.panels
import qs.services.theme

// Panel of the keyboard layout widget (P5-029, user request 2026-12-18): one
// button per layout in use (its code large, its name below), the active one
// filled with a dot; a click switches every keyboard to it. Below, the
// keyboard settings.
Column {
    id: root

    width: Math.max(Math.round(ThemeService.textSize * 18), buttons.implicitWidth)
    spacing: ThemeService.spacing

    TextLabel {
        size: "lg"
        text: TranslationService.tr("keyboard.title")
    }

    Row {
        id: buttons

        spacing: ThemeService.spacingSm

        Repeater {
            model: KeyboardLayoutService.layouts

            Item {
                id: layoutButton

                required property var modelData
                required property int index
                readonly property bool current: layoutButton.index === KeyboardLayoutService.index
                readonly property string name: KeyboardLayoutService.nameOf(layoutButton.modelData.code, layoutButton.modelData.variant)

                width: Math.round(ThemeService.textSize * 7.5)
                height: Math.round(ThemeService.textSize * 5.5)
                activeFocusOnTab: true

                Accessible.role: Accessible.RadioButton
                Accessible.name: layoutButton.name
                Accessible.checkable: true
                Accessible.checked: layoutButton.current
                Accessible.onPressAction: KeyboardLayoutService.select(layoutButton.index)

                Keys.onReturnPressed: KeyboardLayoutService.select(layoutButton.index)
                Keys.onEnterPressed: KeyboardLayoutService.select(layoutButton.index)
                Keys.onSpacePressed: KeyboardLayoutService.select(layoutButton.index)

                Rectangle {
                    id: face

                    anchors.fill: parent
                    radius: ThemeService.radius
                    color: layoutButton.current ? ThemeService.primary : pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surfaceElevated

                    Behavior on color {
                        ColorFade {}
                    }
                }

                FocusRing {
                    shown: layoutButton.activeFocus
                    radius: face.radius
                }

                Rectangle {
                    visible: layoutButton.current
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: ThemeService.spacingSm
                    width: 7
                    height: 7
                    radius: 3.5
                    color: ThemeService.surface
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 2 * ThemeService.spacingSm
                    spacing: 2

                    TextLabel {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        mono: true
                        font.bold: true
                        font.pixelSize: Math.round(ThemeService.textSizeXl * 1.3)
                        color: layoutButton.current ? ThemeService.surface : ThemeService.text
                        text: layoutButton.modelData.label
                    }

                    TextLabel {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        size: "sm"
                        color: layoutButton.current ? ThemeService.surface : ThemeService.textMuted
                        text: layoutButton.name
                    }
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: KeyboardLayoutService.select(layoutButton.index)
                }
            }
        }
    }

    ActionButton {
        text: TranslationService.tr("keyboard.settings")
        onClicked: {
            PanelService.close("");
            SettingsService.openSection("keyboard", "");
        }
    }
}
