pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme

// Quick application menu (P5-010, COMPONENT_SPECS.md §9.3). With `icons`
// (default) the bar shows the icon of each favourite application and a
// click launches it; otherwise, or with none chosen, one button. Hovering
// shows the panel (AppMenuCard: names, keyboard use); a click on the button
// or a right click on an icon pins it, with the keyboard on the first one.
//
// The favourites are a setting of their own, shared by every such widget
// (Settings → Favourite applications): favorites.apps (desktop entry ids,
// in order; ids no longer installed are left out) and favorites.icons (the
// icons in the bar instead of one button).
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        AppMenuCard {
            apps: root.apps
        }
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""

    readonly property var apps: ConfigService.values.favorites?.apps ?? []
    readonly property var entries: root.apps.map(id => ApplicationService.apps.find(a => a.id === id) ?? null).filter(a => a !== null)
    readonly property bool inline: (ConfigService.values.favorites?.icons ?? true) && root.entries.length > 0
    readonly property int box: Math.round(ThemeService.textSize * 1.6) + 8

    function pin() {
        PanelService.toggle(root.widgetId, root.screenScope?.name ?? "");
    }

    width: grid.implicitWidth
    height: grid.implicitHeight

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1

        // One button: no favourites, or icons off.
        UtilityButton {
            visible: !root.inline
            vertical: root.vertical
            icon: "apps"
            label: TranslationService.tr("settings.widget.app-menu")
            onClicked: root.pin()
            onRightClicked: root.pin()
        }

        Repeater {
            model: root.inline ? root.entries : []

            Item {
                id: cell

                required property var modelData
                readonly property string source: ApplicationService.iconSource(cell.modelData.icon ?? "")

                width: root.box
                height: root.box

                Accessible.role: Accessible.Button
                Accessible.name: cell.modelData.name
                Accessible.onPressAction: ApplicationService.launch(cell.modelData.id)

                Image {
                    id: image

                    anchors.centerIn: parent
                    width: Math.round(ThemeService.textSize * 1.4)
                    height: width
                    source: cell.source
                    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Icon {
                    anchors.centerIn: parent
                    visible: cell.source === "" || image.status === Image.Error
                    name: "app"
                    size: "md"
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            root.pin();
                        } else {
                            PanelService.close("");
                            ApplicationService.launch(cell.modelData.id);
                        }
                    }
                }
            }
        }
    }
}
