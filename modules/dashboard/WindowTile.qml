import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.hyprland
import qs.services.theme

// Dashboard tile (P5-024): the active window of the panel's monitor: its
// application's icon and name and its title, centred; 4×1 gives the title
// more room. "No window" when there is none.
DashboardBlock {
    id: root

    readonly property var group: WindowService.groups(root.screen, true).find(g => g.active) ?? null
    readonly property string titleText: HyprlandService.windowTitle(root.screen)
    readonly property string appName: root.group === null ? ""
        : (ApplicationService.applicationName(root.group.appId) || root.group.appId)

    clickable: false
    icon: "app"
    title: TranslationService.tr("dashboard.tile.window")
    centerContent: true

    Row {
        visible: root.titleText !== "" || root.group !== null
        width: parent.width
        spacing: ThemeService.spacingMd

        Item {
            id: appIcon

            readonly property string url: root.group === null ? "" : ApplicationService.applicationIcon(root.group.appId)

            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 2.6)
            height: width

            Image {
                id: image

                anchors.fill: parent
                source: appIcon.url
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }

            Icon {
                anchors.centerIn: parent
                visible: appIcon.url === "" || image.status === Image.Error
                name: "app"
                size: "lg"
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - appIcon.width - parent.spacing

            TextLabel {
                width: parent.width
                elide: Text.ElideRight
                size: "lg"
                font.bold: true
                visible: text !== ""
                text: root.appName
            }

            TextLabel {
                width: parent.width
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                maximumLineCount: 2
                tone: "muted"
                visible: text !== ""
                text: root.titleText
            }
        }
    }

    TextLabel {
        visible: root.titleText === "" && root.group === null
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        tone: "muted"
        text: TranslationService.tr("dashboard.window.none")
    }
}
