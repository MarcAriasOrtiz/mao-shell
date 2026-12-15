pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import "../dashboard"
import qs.services.applications
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-026, COMPONENT_SPECS §21.8): the installed settings
// applications as icons; the one under the pointer or focused is named in
// the header. A click (or Enter, Space) launches it and closes the panel.
DashboardBlock {
    id: root

    property string hoveredName: ""

    clickable: false
    icon: "apps"
    title: TranslationService.tr("control.settingsApps")
    note: root.hoveredName

    TextLabel {
        visible: ApplicationService.settingsApps.length === 0
        width: root.areaWidth
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("control.noSettingsApps")
    }

    Flow {
        width: root.areaWidth
        spacing: ThemeService.spacingSm

        Repeater {
            model: ApplicationService.settingsApps

            SettingsApp {
                required property var modelData

                app: modelData
                compact: true
                onHoveredChanged: {
                    if (hovered)
                        root.hoveredName = modelData.name ?? "";
                    else if (root.hoveredName === (modelData.name ?? ""))
                        root.hoveredName = "";
                }
            }
        }
    }
}
