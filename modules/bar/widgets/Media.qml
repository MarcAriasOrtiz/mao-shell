pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.media
import qs.services.theme
import "mediaWidgetLogic.js" as Logic

// The active player in the bar (COMPONENT_SPECS.md §13.2): cover, application
// icon, title, artist and play/pause. Hovering opens the media dashboard and a
// click outside the button pins it. Hidden without players. On a vertical bar
// it shows the cover and the button.
//
// Settings: maxWidth - longest the text may grow, in pixels (default 260; at
// most a sixth of the monitor).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null
    // Its own buttons show hover and press (WidgetHost).
    readonly property bool hoverBackdrop: false

    property Component panel: Component {
        MediaDashboard {}
    }

    readonly property var player: MediaService.active
    readonly property var button: Logic.playButton(root.player)
    readonly property string stateText: root.player === null ? "" : TranslationService.tr(`media.${root.player.state}`)
    readonly property string appIcon: ApplicationService.applicationIcon(root.player?.desktopEntry || root.player?.identity || "")
    readonly property real maxWidth: Math.min(Math.max(60, root.settings?.maxWidth ?? 260), (root.screenScope?.width ?? 1920) / 6)
    readonly property real coverSize: Math.round(ThemeService.textSize * 1.9)

    width: root.player === null ? 0 : grid.implicitWidth
    height: root.player === null ? 0 : grid.implicitHeight

    Accessible.role: Accessible.Grouping
    Accessible.name: root.player === null ? "" : `${root.stateText}: ${Logic.trackLine(root.player)}`

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        CoverArt {
            width: root.coverSize
            height: root.coverSize
            iconSize: "sm"
            source: root.player?.artUrl ?? ""
        }

        Image {
            visible: !root.vertical && status === Image.Ready
            width: ThemeService.textSize * 1.4
            height: width
            source: root.appIcon
            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            asynchronous: true
        }

        Row {
            id: texts

            readonly property real titleWidth: Math.min(title.implicitWidth, root.maxWidth)

            visible: !root.vertical
            spacing: ThemeService.spacingSm

            TextLabel {
                id: title

                width: texts.titleWidth
                text: root.player?.title || TranslationService.tr("media.untitled")
            }

            TextLabel {
                id: artist

                // What the title leaves, when it is enough to read something.
                readonly property real rest: root.maxWidth - texts.titleWidth - texts.spacing

                visible: text !== "" && artist.rest >= 40
                width: Math.min(implicitWidth, Math.max(0, artist.rest))
                text: Logic.subtitle(root.player)
                tone: "muted"
            }
        }

        IconButton {
            icon: root.button.icon
            iconSize: "md"
            iconTone: "bar"
            enabled: root.button.enabled
            label: TranslationService.tr(`media.${root.button.action}`)
            onClicked: MediaService.togglePlaying("")
        }
    }
}
