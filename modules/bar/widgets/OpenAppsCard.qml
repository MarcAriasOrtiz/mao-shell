pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../../../services/applications/windowLogic.js" as Logic

// Panel of the open applications widget (P5-009): the logo and name of the
// application under the pointer, then its windows by title; the focused one
// is checked. Choosing one focuses it and closes the panel.
Column {
    id: root

    // windowLogic group, or null.
    property var group: null

    width: Math.round(ThemeService.textSize * 20)
    spacing: ThemeService.spacingSm

    // Header: the application's logo, large, and its name.
    Row {
        width: parent.width
        spacing: ThemeService.spacingMd

        Item {
            id: logo

            readonly property string source: ApplicationService.applicationIcon(root.group?.appId ?? "")

            width: Math.round(ThemeService.textSize * 3.4)
            height: width

            Image {
                id: logoImage

                anchors.fill: parent
                source: logo.source
                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }

            Icon {
                anchors.centerIn: parent
                visible: logo.source === "" || logoImage.status === Image.Error
                name: "app"
                size: "xl"
                tone: "muted"
            }
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            size: "lg"
            width: parent.width - logo.width - parent.spacing
            elide: Text.ElideRight
            text: ApplicationService.applicationName(root.group?.appId ?? "") || Logic.fallbackName(root.group?.appId ?? "") || TranslationService.tr("openApps.unknown")
        }
    }

    Repeater {
        model: root.group?.windows ?? []

        OptionRow {
            required property var modelData

            width: root.width
            text: modelData.title || TranslationService.tr("openApps.untitled")
            selected: modelData.activated
            onClicked: {
                WindowService.activate(modelData.id);
                PanelService.close("");
            }
        }
    }
}
