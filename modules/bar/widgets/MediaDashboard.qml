pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.media
import qs.services.theme
import "mediaWidgetLogic.js" as Logic

// Media dashboard (COMPONENT_SPECS.md §13.4): cover, track, controls the player
// supports and, with several players, which one is active. A click on the
// cover shows the application when the player allows it.
Column {
    id: root

    readonly property int contentWidth: 380
    readonly property var player: MediaService.active
    readonly property var button: Logic.playButton(root.player)
    readonly property bool canRaise: root.player?.canRaise ?? false

    width: root.contentWidth
    spacing: ThemeService.spacingLg

    TextLabel {
        visible: root.player === null
        width: parent.width
        text: TranslationService.tr("media.none")
        tone: "muted"
    }

    Row {
        visible: root.player !== null
        spacing: ThemeService.spacingLg

        CoverArt {
            id: cover

            width: 140
            height: 140
            radius: ThemeService.radius
            source: root.player?.artUrl ?? ""

            Accessible.role: root.canRaise ? Accessible.Button : Accessible.Graphic
            Accessible.name: root.canRaise ? TranslationService.tr("media.open", { name: root.player?.identity ?? "" }) : ""
            Accessible.ignored: !root.canRaise

            MouseArea {
                anchors.fill: parent
                enabled: root.canRaise
                cursorShape: root.canRaise ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: MediaService.raise("")
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: root.contentWidth - cover.width - ThemeService.spacingLg
            spacing: ThemeService.spacingSm

            TextLabel {
                width: parent.width
                text: root.player?.title || TranslationService.tr("media.untitled")
                size: "lg"
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }

            TextLabel {
                width: parent.width
                visible: text !== ""
                text: root.player?.artist ?? ""
            }

            TextLabel {
                width: parent.width
                text: root.player === null ? "" : `${root.player.identity} · ${TranslationService.tr(`media.${root.player.state}`)}`
                size: "sm"
                tone: "muted"
            }

            Row {
                spacing: ThemeService.spacing

                IconButton {
                    icon: "previous"
                    enabled: Logic.canGo(root.player, "previous")
                    label: TranslationService.tr("media.previous")
                    onClicked: MediaService.previous("")
                }

                IconButton {
                    icon: root.button.icon
                    enabled: root.button.enabled
                    label: TranslationService.tr(`media.${root.button.action}`)
                    onClicked: MediaService.togglePlaying("")
                }

                IconButton {
                    icon: "next"
                    enabled: Logic.canGo(root.player, "next")
                    label: TranslationService.tr("media.next")
                    onClicked: MediaService.next("")
                }
            }
        }
    }

    Column {
        visible: MediaService.players.length > 1
        spacing: ThemeService.spacingSm

        TextLabel {
            text: TranslationService.tr("media.players")
            font.bold: true
        }

        Repeater {
            // By index, so a track change does not rebuild the rows.
            model: MediaService.players.length

            delegate: OptionRow {
                required property int index
                readonly property var entry: MediaService.players[index] ?? null

                width: root.contentWidth
                text: entry?.identity ?? ""
                detail: entry === null ? "" : [TranslationService.tr(`media.${entry.state}`), Logic.trackLine(entry)].filter(t => t !== "").join(" · ")
                selected: entry !== null && entry.id === MediaService.activeId
                onClicked: {
                    if (entry !== null)
                        MediaService.select(entry.id);
                }
            }
        }
    }
}
