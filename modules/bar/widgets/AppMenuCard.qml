pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.focus

// Panel of the quick application menu (P5-010): the favourite applications
// that are installed, each with its icon and name; a click, Enter or Space
// launches it through ApplicationService and closes the panel. Up and Down
// (or Tab) move between them; pinned, the first one has the keyboard. With
// a button to choose or change them in Settings → Favourite applications.
Column {
    id: root

    // Desktop entry ids.
    property var apps: []
    readonly property var entries: root.apps.map(id => ApplicationService.apps.find(a => a.id === id) ?? null).filter(a => a !== null)
    property string error: ""

    function launch(id: string) {
        root.error = ApplicationService.launch(id);
        if (root.error === "")
            PanelService.close("");
    }

    width: Math.round(ThemeService.textSize * 16)
    spacing: ThemeService.spacingSm

    TextLabel {
        size: "lg"
        text: TranslationService.tr("settings.widget.app-menu")
    }

    TextLabel {
        visible: root.entries.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: TranslationService.tr("appMenu.empty")
    }

    Column {
        width: parent.width

        Repeater {
            id: list

            model: root.entries

            Rectangle {
                id: item

                required property var modelData
                required property int index

                width: root.width
                height: Math.round(ThemeService.textSize * 2.4)
                radius: ThemeService.radiusSm
                color: pointer.containsMouse || item.activeFocus && FocusService.keyboard ? ThemeService.surfaceHovered : "transparent"
                border.width: item.activeFocus && FocusService.keyboard ? 2 : 0
                border.color: ThemeService.borderFocused
                activeFocusOnTab: true

                Accessible.role: Accessible.Button
                Accessible.name: item.modelData.name
                Accessible.onPressAction: root.launch(item.modelData.id)

                Keys.onReturnPressed: root.launch(item.modelData.id)
                Keys.onEnterPressed: root.launch(item.modelData.id)
                Keys.onSpacePressed: root.launch(item.modelData.id)
                Keys.onUpPressed: item.nextItemInFocusChain(false)?.forceActiveFocus()
                Keys.onDownPressed: item.nextItemInFocusChain(true)?.forceActiveFocus()

                Component.onCompleted: {
                    if (item.index === 0 && PanelService.mode === "pinned")
                        item.forceActiveFocus();
                }

                Image {
                    id: image

                    anchors.left: parent.left
                    anchors.leftMargin: ThemeService.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(ThemeService.textSize * 1.6)
                    height: width
                    source: ApplicationService.iconSource(item.modelData.icon ?? "")
                    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                TextLabel {
                    anchors.left: image.right
                    anchors.leftMargin: ThemeService.spacing
                    anchors.right: parent.right
                    anchors.rightMargin: ThemeService.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: item.modelData.name
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.launch(item.modelData.id)
                }
            }
        }
    }

    ActionButton {
        text: TranslationService.tr(root.entries.length === 0 ? "appMenu.choose" : "appMenu.edit")
        onClicked: {
            PanelService.close("");
            SettingsService.openSection("favorites", "");
        }
    }

    TextLabel {
        visible: root.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: root.error === "" ? "" : TranslationService.tr(root.error)
    }
}
