pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config

// Quick application menu (P5-010, COMPONENT_SPECS.md §9.3): a button whose
// panel (AppMenuCard) lists the favourite applications to launch. Hovering
// shows it, a click pins it with the keyboard on the first application.
//
// Settings:
//   apps - desktop entry ids, in order, up to 12 (Settings → Bars, the
//          widget's options); ids no longer installed are left out.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    property Component panel: Component {
        AppMenuCard {
            apps: root.settings.apps ?? []
        }
    }

    icon: "apps"
    label: TranslationService.tr("settings.widget.app-menu")
    // Clicks go to WidgetHost, which pins the panel.
    takesClicks: false
}
