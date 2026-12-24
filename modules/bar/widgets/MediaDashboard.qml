pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.indicators
import qs.components.text
import qs.services.config
import qs.services.media
import qs.services.theme
import "mediaWidgetLogic.js" as Logic

// Media dashboard (COMPONENT_SPECS.md §13.4): cover, track, time played, controls the player
// supports and, with several players, which one is active. A click on the
// cover shows the application when the player allows it.
Column {
    id: root

    readonly property int contentWidth: Math.round(380 * ThemeService.uiScale)
    readonly property var player: MediaService.active
    readonly property var button: Logic.playButton(root.player)
    readonly property bool canRaise: root.player?.canRaise ?? false

    property var position: null
    readonly property bool canSeek: (root.player?.canSeek ?? false) && root.player.canControl && root.progress !== null && root.progress.length !== ""
    readonly property var progress: Logic.progress(root.position, root.player?.lengthSeconds)

    width: root.contentWidth
    spacing: ThemeService.spacingLg

    function readPosition() {
        root.position = MediaService.position("");
    }

    // Also while paused: another application may seek. Local read, and only while the dashboard is open.
    Timer {
        interval: 1000
        running: root.player !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: root.readPosition()
    }

    // Later: `progress` may be the binding that evaluated `player`.
    onPlayerChanged: Qt.callLater(root.readPosition)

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

            width: Math.round(140 * ThemeService.uiScale)
            height: Math.round(140 * ThemeService.uiScale)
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

    // The answer to a seek, before the next second.
    Timer {
        id: afterSeek

        interval: 50
        onTriggered: root.readPosition()
    }

    Column {
        visible: root.player !== null && root.progress !== null
        spacing: ThemeService.spacingSm

        Slider {
            id: seekBar

            readonly property real length: root.player?.lengthSeconds ?? 0
            // The track the drag started on; a drag that outlives it is dropped.
            property string dragged: ""
            readonly property string track: `${root.player?.id ?? ""}\n${Logic.trackLine(root.player)}`

            visible: root.canSeek
            width: root.contentWidth
            label: TranslationService.tr("media.position")
            value: root.progress?.level ?? 0
            step: 5 / Math.max(5, seekBar.length)
            precision: 1 / Math.max(1, seekBar.length)
            onDraggingChanged: {
                if (seekBar.dragging)
                    seekBar.dragged = seekBar.track;
            }
            onCommitted: value => {
                const other = seekBar.dragged !== "" && seekBar.dragged !== seekBar.track;
                seekBar.dragged = "";
                if (!other && MediaService.seek("", value * seekBar.length))
                    afterSeek.restart();
            }
        }

        Meter {
            visible: root.progress !== null && root.progress.length !== "" && !root.canSeek
            width: root.contentWidth
            highAt: 2
            animated: false
            value: root.progress?.level ?? 0
        }

        Item {
            width: root.contentWidth
            height: elapsed.height

            TextLabel {
                id: elapsed

                text: seekBar.dragging ? Logic.time(seekBar.target * seekBar.length) : root.progress?.position ?? ""
                size: "sm"
                tone: "muted"
                mono: true
            }

            TextLabel {
                anchors.right: parent.right
                text: root.progress?.length ?? ""
                size: "sm"
                tone: "muted"
                mono: true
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
