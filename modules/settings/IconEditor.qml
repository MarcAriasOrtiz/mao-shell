pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.theme
import "../../components/icons/iconLogic.js" as Icons

// The icon editor of the settings window (P4-027): every icon with how it
// looks now. Choosing one shows it larger, replaces it with an SVG file
// (IconService.importFile) and switches between the user's file and the base
// icon (the setting icons.base, through SettingsService). The user's files
// are never deleted from here.
Column {
    id: root

    property string selected: ""
    readonly property var baseNames: ConfigService.values.icons?.base ?? []
    readonly property bool hasFile: root.selected !== "" && Object.prototype.hasOwnProperty.call(IconService.custom, root.selected)
    readonly property bool keepsBase: root.baseNames.includes(root.selected)
    property string message: ""
    readonly property real tile: Math.round(ThemeService.textSize * 5.5)

    function lookOf(name: string): string {
        if (!Object.prototype.hasOwnProperty.call(IconService.custom, name))
            return "base";
        return IconService.isCustom(name) ? "custom" : "kept";
    }

    spacing: ThemeService.spacingMd

    Connections {
        target: IconService

        function onImportStateChanged() {
            const s = IconService.importState;
            if (s.name !== root.selected || s.status === "reading")
                return;
            root.message = TranslationService.tr(s.status === "ok" ? "settings.icons.replaced" : s.status);
            if (s.status === "ok")
                path.text = "";
        }
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: Icons.NAMES

            Item {
                id: cell

                required property string modelData
                readonly property string look: root.lookOf(cell.modelData)

                width: root.tile
                height: root.tile
                activeFocusOnTab: true

                Accessible.role: Accessible.Button
                Accessible.name: cell.modelData
                Accessible.description: TranslationService.tr(`settings.icons.state.${cell.look}`)
                Accessible.onPressAction: root.selected = cell.modelData

                Keys.onReturnPressed: root.selected = cell.modelData
                Keys.onEnterPressed: root.selected = cell.modelData
                Keys.onSpacePressed: root.selected = cell.modelData

                Rectangle {
                    id: cellBackground

                    anchors.fill: parent
                    radius: ThemeService.radius
                    color: root.selected === cell.modelData || pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surfaceElevated
                    border.width: root.selected === cell.modelData ? 2 : 0
                    border.color: ThemeService.primary
                }

                FocusRing {
                    shown: cell.activeFocus
                    radius: cellBackground.radius
                }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round(root.tile * 0.18)
                    name: cell.modelData
                    size: "lg"
                }

                // A dot marks the icons that use the user's file.
                Rectangle {
                    visible: cell.look === "custom"
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: ThemeService.spacingSm
                    width: 8
                    height: 8
                    radius: 4
                    color: ThemeService.primary
                }

                TextLabel {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: ThemeService.spacingSm
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 2 * ThemeService.spacingSm
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    size: "sm"
                    tone: "muted"
                    text: cell.modelData
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.selected = cell.modelData;
                        root.message = "";
                    }
                }
            }
        }
    }

    // The chosen icon.
    Rectangle {
        visible: root.selected !== ""
        width: parent.width
        height: detail.height + 2 * ThemeService.spacingMd
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated

        Row {
            id: detail

            x: ThemeService.spacingMd
            y: ThemeService.spacingMd
            width: parent.width - 2 * ThemeService.spacingMd
            spacing: ThemeService.spacingLg

            Icon {
                name: root.selected
                size: "xl"
            }

            Column {
                width: parent.width - x
                spacing: ThemeService.spacingSm

                TextLabel {
                    font.bold: true
                    text: root.selected
                }

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr(`settings.icons.state.${root.lookOf(root.selected)}`)
                }

                ActionButton {
                    visible: root.hasFile
                    text: TranslationService.tr(root.keepsBase ? "settings.icons.useMine" : "settings.icons.useBase")
                    onClicked: {
                        const rest = root.baseNames.filter(n => n !== root.selected);
                        const error = SettingsService.apply("icons.base", root.keepsBase ? rest : rest.concat([root.selected]));
                        root.message = error === "" ? "" : TranslationService.tr(error);
                    }
                }

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    text: TranslationService.tr("settings.icons.replaceHint", { dir: IconService.userDir })
                }

                Row {
                    spacing: ThemeService.spacingSm

                    TextField {
                        id: path

                        width: Math.min(detail.width - root.tile * 2, 420)
                        icon: "file"
                        placeholder: "~/Imágenes/icono.svg"
                        label: TranslationService.tr("settings.icons.path")
                        onAccepted: replace.clicked()
                        onEdited: root.message = ""
                    }

                    ActionButton {
                        id: replace

                        anchors.verticalCenter: path.verticalCenter
                        text: TranslationService.tr("settings.icons.replace")
                        busy: IconService.importState.status === "reading"
                        onClicked: {
                            const error = IconService.importFile(root.selected, path.text);
                            root.message = error === "" ? "" : TranslationService.tr(error);
                        }
                    }
                }

                TextLabel {
                    visible: root.message !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    color: IconService.importState.status === "ok" && root.message === TranslationService.tr("settings.icons.replaced") ? ThemeService.success : ThemeService.error
                    text: root.message
                }
            }
        }
    }
}
