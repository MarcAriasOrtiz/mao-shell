pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme

// Dashboard tile (P5-024): the keyboard layout, large and centred; 2×1 adds
// its full name and every layout, the current one marked. A click switches
// to the next layout when there are several; a click on a layout's chip
// switches to that one.
DashboardBlock {
    id: root

    clickable: KeyboardLayoutService.multiple
    showHeader: !root.narrow
    icon: "keyboard"
    title: TranslationService.tr("dashboard.tile.keyboard")
    centerContent: true
    onClicked: KeyboardLayoutService.next()

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        TextLabel {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * (root.narrow ? 1.8 : 1.6))
            font.bold: true
            mono: true
            visible: KeyboardLayoutService.available
            text: KeyboardLayoutService.label
        }

        TextLabel {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            size: "sm"
            tone: "muted"
            visible: !root.narrow && KeyboardLayoutService.available && text !== ""
            text: KeyboardLayoutService.keymap
        }

        // Every layout, the current one filled.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.narrow && KeyboardLayoutService.multiple
            spacing: ThemeService.spacingSm

            Repeater {
                model: KeyboardLayoutService.layouts

                Rectangle {
                    id: chip

                    required property var modelData
                    required property int index
                    readonly property bool current: chip.index === KeyboardLayoutService.index

                    width: label.implicitWidth + ThemeService.spacingMd * 2
                    height: label.implicitHeight + ThemeService.spacingSm
                    radius: height / 2
                    color: chip.current ? ThemeService.primary : "transparent"
                    border.width: chip.current ? 0 : 1
                    border.color: ThemeService.border

                    TextLabel {
                        id: label

                        anchors.centerIn: parent
                        size: "sm"
                        mono: true
                        font.bold: chip.current
                        color: chip.current ? ThemeService.surface : ThemeService.text
                        text: chip.modelData.label
                    }

                    // A click switches to this layout (P5-029).
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: KeyboardLayoutService.select(chip.index)
                    }
                }
            }
        }

        TextLabel {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            size: "sm"
            tone: "muted"
            visible: !KeyboardLayoutService.available
            text: TranslationService.tr("dashboard.keyboard.unavailable")
        }
    }
}
