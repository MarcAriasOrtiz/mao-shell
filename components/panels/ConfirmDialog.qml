import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../../services/panels/panelLogic.js" as Logic

// The confirmation asked through PanelService.confirm, drawn by SurfaceWindow.
// The focus starts on Cancel when the request is destructive, and Tab and the
// arrows stay between the two buttons. A click outside cancels.
FocusScope {
    id: root

    required property var dialog
    // Dims what is behind, when the window does not already.
    property bool scrim: true

    function answer(accepted: bool) {
        PanelService.answer(root.dialog.id, accepted);
    }

    Component.onCompleted: (Logic.defaultChoice(root.dialog) === "confirm" ? confirm : cancel).forceActiveFocus()

    Rectangle {
        anchors.fill: parent
        visible: root.scrim
        color: ThemeService.overlay
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onClicked: root.answer(false)
        onWheel: wheel => wheel.accepted = true
    }

    Surface {
        id: box

        anchors.centerIn: parent
        width: Math.min(420, root.width - 2 * ThemeService.spacingXl)
        elevated: true
        bordered: true
        radius: ThemeService.radiusLg
        padding: ThemeService.spacingXl

        Accessible.role: Accessible.AlertMessage
        Accessible.name: root.dialog.title
        Accessible.description: root.dialog.message

        Column {
            width: box.width - 2 * box.padding
            spacing: ThemeService.spacingLg

            Row {
                spacing: ThemeService.spacingMd
                width: parent.width

                Icon {
                    id: icon

                    name: root.dialog.icon
                    size: "lg"
                    tone: root.dialog.destructive ? "warning" : "primary"
                }

                TextLabel {
                    width: parent.width - icon.width - parent.spacing
                    text: root.dialog.title
                    size: "lg"
                    font.bold: true
                    wrapMode: Text.Wrap
                }
            }

            TextLabel {
                width: parent.width
                visible: text !== ""
                text: root.dialog.message
                tone: "muted"
                wrapMode: Text.Wrap
                maximumLineCount: 8
            }

            Row {
                anchors.right: parent.right
                spacing: ThemeService.spacingMd

                ActionButton {
                    id: cancel

                    text: TranslationService.tr("dialog.cancel")
                    onClicked: root.answer(false)
                    KeyNavigation.tab: confirm
                    KeyNavigation.backtab: confirm
                    KeyNavigation.right: confirm
                }

                ActionButton {
                    id: confirm

                    text: root.dialog.confirmText
                    destructive: root.dialog.destructive
                    emphasized: !root.dialog.destructive
                    onClicked: root.answer(true)
                    KeyNavigation.tab: cancel
                    KeyNavigation.backtab: cancel
                    KeyNavigation.left: cancel
                }
            }
        }

        // Clicks on the box do not cancel.
        MouseArea {
            z: -1
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
    }
}
