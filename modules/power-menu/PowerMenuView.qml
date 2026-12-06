pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.session
import qs.services.theme

// The power menu's content: one button per available action, and the failure
// of the last one. Only a click or a key acts; the pointer only moves the
// focus. Left and Right move the focus and wrap around.
FocusScope {
    id: root

    // One step per key press: a held key would run around the menu.
    function move(from: int, step: int, event: var) {
        console.debug(log, `arrow at ${from}, step ${step}, repeat ${event.isAutoRepeat}`);
        if (!event.isAutoRepeat)
            buttons.itemAt((from + step + buttons.count) % buttons.count)?.forceActiveFocus();
    }

    LoggingCategory {
        id: log
        name: "mao.modules.power-menu"
        defaultLogLevel: LoggingCategory.Info
    }

    // Diagnostics: keyboard focus of the window.
    readonly property bool windowActive: Window.active

    onWindowActiveChanged: console.debug(log, `keyboard focus ${root.windowActive}`)

    Component.onCompleted: {
        SessionService.clearError();
        SessionService.refresh();
    }

    Surface {
        id: box

        anchors.centerIn: parent
        width: column.width + 2 * box.padding
        height: column.height + 2 * box.padding
        translucent: true
        bordered: true
        radius: ThemeService.radiusLg
        padding: ThemeService.spacingXl

        // Clicks on the box do not close the menu.
        MouseArea {
            anchors.fill: parent
            anchors.margins: -box.padding
            acceptedButtons: Qt.AllButtons
        }

        Column {
            id: column

            spacing: ThemeService.spacingLg

            Row {
                id: row

                spacing: ThemeService.spacingMd

                Repeater {
                    id: buttons

                    model: SessionService.actions.filter(a => a.available)

                    delegate: IconButton {
                        id: button

                        required property var modelData
                        required property int index

                        width: 120
                        height: 104
                        icon: modelData.icon
                        text: TranslationService.tr(`session.${modelData.name}`)
                        label: text
                        enabled: SessionService.busy === ""
                        focus: index === 0
                        hoverStyle: false
                        // Pointer and arrows share the selection.
                        onPointed: button.forceActiveFocus()
                        onClicked: SessionService.request(modelData.name)
                        Keys.onLeftPressed: event => root.move(index, -1, event)
                        Keys.onRightPressed: event => root.move(index, 1, event)
                    }
                }
            }

            TextLabel {
                visible: buttons.count === 0
                text: TranslationService.tr("session.none")
                tone: "muted"
            }

            Row {
                visible: SessionService.error !== ""
                spacing: ThemeService.spacing

                Icon {
                    id: errorIcon

                    anchors.verticalCenter: parent.verticalCenter
                    name: "error"
                    tone: "error"
                }

                TextLabel {
                    width: Math.max(240, row.width - errorIcon.width - ThemeService.spacing)
                    text: SessionService.error === "" ? "" : TranslationService.tr(SessionService.error)
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
