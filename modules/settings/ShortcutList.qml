pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme

// The shortcuts section of the settings window (P4-029, COMPONENT_SPECS.md
// §29), read only: each mao-shell global shortcut with the keys bound to it
// in Hyprland, the keys that do more than one thing, and every Hyprland bind.
// Binds are read when the section opens and after a Hyprland reload
// (BindService); this view never writes the Hyprland configuration and only
// shows how a bind is written.
Column {
    id: root

    property bool showAll: false

    spacing: ThemeService.spacingMd

    Component.onCompleted: BindService.refresh()

    Row {
        spacing: ThemeService.spacingMd

        ActionButton {
            text: TranslationService.tr("settings.shortcuts.refresh")
            busy: BindService.status === "loading"
            onClicked: BindService.refresh()
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            visible: BindService.status === "unavailable" || BindService.status === "error"
            size: "sm"
            color: ThemeService.error
            text: TranslationService.tr(`settings.shortcuts.status.${BindService.status}`)
        }
    }

    TextLabel {
        visible: BindService.configError !== ""
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        color: ThemeService.warning
        text: TranslationService.tr("settings.shortcuts.configError", { path: BindService.configPath })
    }

    // mao-shell's shortcuts.
    Repeater {
        model: BindService.shortcuts

        Rectangle {
            id: shortcut

            required property var modelData

            width: root.width
            height: shortcutRow.height + 2 * ThemeService.spacingSm
            radius: ThemeService.radius
            color: ThemeService.surfaceElevated

            Accessible.role: Accessible.StaticText
            Accessible.name: `${description.text}: ${keys.text}. ${stateLabel.text}`

            Item {
                id: shortcutRow

                x: ThemeService.spacingMd
                y: ThemeService.spacingSm
                width: parent.width - 2 * ThemeService.spacingMd
                height: Math.max(names.height, keyColumn.height)

                Column {
                    id: names

                    anchors.left: parent.left
                    anchors.right: keyColumn.left
                    anchors.rightMargin: ThemeService.spacingMd
                    anchors.verticalCenter: parent.verticalCenter

                    TextLabel {
                        id: description

                        width: parent.width
                        elide: Text.ElideRight
                        text: TranslationService.tr(`settings.shortcut.${shortcut.modelData.name}`)
                    }

                    TextLabel {
                        width: parent.width
                        elide: Text.ElideRight
                        size: "sm"
                        tone: "muted"
                        mono: true
                        text: shortcut.modelData.qualified
                    }
                }

                Column {
                    id: keyColumn

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    TextLabel {
                        id: keys

                        anchors.right: parent.right
                        mono: shortcut.modelData.combos.length > 0
                        font.bold: shortcut.modelData.combos.length > 0
                        tone: shortcut.modelData.combos.length > 0 ? "normal" : "muted"
                        text: shortcut.modelData.combos.length > 0 ? shortcut.modelData.combos.join("  ·  ") : TranslationService.tr("settings.shortcuts.noKey")
                    }

                    TextLabel {
                        id: stateLabel

                        anchors.right: parent.right
                        size: "sm"
                        color: shortcut.modelData.state === "bound" ? ThemeService.success
                            : shortcut.modelData.state === "conflict" ? ThemeService.warning : ThemeService.textMuted
                        text: TranslationService.tr(`settings.shortcuts.state.${shortcut.modelData.state}`)
                    }
                }
            }
        }
    }

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.shortcuts.howTo")
    }

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        mono: true
        text: 'hl.bind("SUPER + C", hl.dsp.global("mao-shell:panel-clock"))'
    }

    // Keys that do more than one thing.
    TextLabel {
        topPadding: ThemeService.spacingMd
        font.bold: true
        text: TranslationService.tr("settings.shortcuts.conflicts")
    }

    TextLabel {
        visible: BindService.status === "ready" && BindService.conflicts.length === 0
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.shortcuts.noConflicts")
    }

    Repeater {
        model: BindService.conflicts

        BindLine {
            required property var modelData

            combo: modelData.combo
            detail: modelData.binds.map(b => b.dispatcher).join(", ")
            submap: modelData.submap
            warn: true
        }
    }

    // Every Hyprland bind.
    ActionButton {
        visible: BindService.binds.length > 0
        text: TranslationService.tr(root.showAll ? "settings.shortcuts.hideAll" : "settings.shortcuts.showAll", { count: BindService.binds.length })
        onClicked: root.showAll = !root.showAll
    }

    Repeater {
        model: root.showAll ? BindService.binds : []

        BindLine {
            required property var modelData

            combo: modelData.combo
            // Lua binds only give an opaque reference as their argument.
            detail: /^\d+$/.test(modelData.arg) || modelData.arg === "" ? modelData.dispatcher : `${modelData.dispatcher} ${modelData.arg}`
            submap: modelData.submap
        }
    }

    // A key combination and what it does.
    component BindLine: Item {
        id: line

        property string combo: ""
        property string detail: ""
        property string submap: ""
        property bool warn: false

        width: root.width
        height: Math.max(comboLabel.height, detailLabel.height)

        TextLabel {
            id: comboLabel

            width: Math.round(root.width * 0.4)
            elide: Text.ElideRight
            mono: true
            color: line.warn ? ThemeService.warning : ThemeService.text
            text: line.combo
        }

        TextLabel {
            id: detailLabel

            anchors.left: comboLabel.right
            anchors.leftMargin: ThemeService.spacingMd
            anchors.right: parent.right
            elide: Text.ElideRight
            tone: "muted"
            text: line.submap === "" ? line.detail : `${line.detail}  (${TranslationService.tr("settings.shortcuts.submap", { name: line.submap })})`
        }
    }
}
