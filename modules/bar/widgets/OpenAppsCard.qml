pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../../../services/applications/windowLogic.js" as Logic

// Panel of the open applications widget (P5-009): the windows of the
// application under the pointer, by title; the focused one is checked.
// Choosing one focuses it and closes the panel.
Column {
    id: root

    // windowLogic group, or null.
    property var group: null

    width: Math.round(ThemeService.textSize * 20)
    spacing: ThemeService.spacingSm

    TextLabel {
        size: "lg"
        width: parent.width
        elide: Text.ElideRight
        text: ApplicationService.applicationName(root.group?.appId ?? "") || Logic.fallbackName(root.group?.appId ?? "") || TranslationService.tr("openApps.unknown")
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
