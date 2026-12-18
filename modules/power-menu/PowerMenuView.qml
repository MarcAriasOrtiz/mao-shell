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

    // Locking from here (P5-017): the buttons shrink and fade away quickly
    // over the blurred backdrop, which the lock captures and carries on
    // blurring; the menu is closed behind the lock.
    opacity: LockService.entering ? 0 : 1
    scale: LockService.entering && ThemeService.moving ? 0.94 : 1

    Behavior on opacity {
        NumberAnimation {
            duration: 200
            easing.type: Easing.InQuad
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: 200
            easing.type: Easing.InQuad
        }
    }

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

    // The buttons grow with the monitor (P5-012, user request 2026-12-14):
    // about a tenth of its width each, never smaller than before.
    // Settings → Power menu → size (percent) scales them and their icons.
    readonly property real scaling: Math.max(0.5, Math.min(2.5, (ConfigService.values.powerMenu?.size ?? 100) / 100))
    readonly property real buttonWidth: Math.round(Math.max(120, Math.min(260, root.width * 0.1)) * root.scaling * ThemeService.uiScale)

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
        padding: ThemeService.spacingXl * 1.5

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

                    // Lock first, when the lock screen is there (P5-017).
                    model: (LockService.available ? [{ name: "lock", icon: "lock", available: true }] : []).concat(SessionService.actions.filter(a => a.available))

                    delegate: IconButton {
                        id: button

                        required property var modelData
                        required property int index

                        width: root.buttonWidth
                        height: Math.round(root.buttonWidth * 0.9)
                        icon: modelData.icon
                        iconSize: "xl"
                        textSize: root.scaling >= 1.3 ? "lg" : "normal"
                        iconScaling: root.scaling * 1.3
                        text: TranslationService.tr(`session.${modelData.name}`)
                        label: text
                        enabled: SessionService.busy === ""
                        focus: index === 0
                        hoverStyle: false
                        // Pointer and arrows share the selection.
                        onPointed: button.forceActiveFocus()
                        onClicked: {
                            if (modelData.name === "lock") {
                                LockService.lock();
                            } else {
                                SessionService.request(modelData.name);
                            }
                        }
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
                    width: Math.max(Math.round(240 * ThemeService.uiScale), row.width - errorIcon.width - ThemeService.spacing)
                    text: SessionService.error === "" ? "" : TranslationService.tr(SessionService.error)
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
