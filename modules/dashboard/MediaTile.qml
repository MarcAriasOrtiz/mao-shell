pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick as QQ
import QtQuick.Effects
import qs.components.buttons
import qs.components.indicators
import qs.components.text
import "../bar/widgets"
import qs.services.audio
import qs.services.config
import qs.services.media
import qs.services.panels
import qs.services.theme
import "../bar/widgets/mediaWidgetLogic.js" as Logic

// Dashboard tile (P5-024): what plays (MediaService's active player).
//   1×1  the cover with the play button over it;
//   1×2  the cover, the title and the controls below;
//   2×1  the cover beside the title, artist and controls; 4×1 adds the
//        playback line;
//   2×2  a large cover with the title, artist, controls and the playback
//        line with its times centred below it.
// Option `background`: plain, or the cover blurred behind everything.
// Option `wave` (two cells wide and more): the sound wave of what plays
// (VisualizerService, the same capture as the bar's), faint behind the
// text and controls. The
// position is read each second only while the tile is shown and a player
// exists. A click on an empty part opens the media dashboard.
DashboardBlock {
    id: root

    readonly property var player: MediaService.active
    readonly property var button: Logic.playButton(root.player)
    property var position: null
    readonly property var progress: Logic.progress(root.position, root.player?.lengthSeconds)
    readonly property bool showsLine: (root.size === "large" || root.cells.width >= 4) && root.progress !== null && root.progress.length !== ""

    readonly property bool showsWave: root.options.wave !== "off" && root.cells.width >= 2 && root.player !== null
    readonly property var values: VisualizerService.values

    function four(k: int): vector4d {
        const v = root.values;
        return Qt.vector4d(v[k] ?? 0, v[k + 1] ?? 0, v[k + 2] ?? 0, v[k + 3] ?? 0);
    }

    function readPosition() {
        root.position = MediaService.position("");
    }

    showHeader: false
    onClicked: PanelService.openSubpanel("media")
    backdrop: root.options.background === "cover" && (root.player?.artUrl ?? "") !== "" ? blurredCover : null

    // QtQuick's (the bar's Timer widget shares the name).
    QQ.Timer {
        interval: 1000
        running: root.visible && root.showsLine && root.player !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: root.readPosition()
    }

    Component {
        id: blurredCover

        Item {
            Image {
                id: coverImage

                anchors.fill: parent
                source: root.player?.artUrl ?? ""
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: coverImage
                blurEnabled: true
                blur: 1.0
                blurMax: 48
                opacity: 0.45
            }

            // Keeps the text readable over bright covers.
            Rectangle {
                anchors.fill: parent
                color: ThemeService.surfaceElevated
                opacity: 0.45
            }
        }
    }

    VisualizerConsumer {
        active: root.visible && root.showsWave
    }

    // The wave: across the bottom, beside the cover (below it at 2×2).
    ShaderEffect {
        readonly property color accentColor: ThemeService.accent

        visible: root.showsWave && VisualizerService.running
        x: root.size === "large" ? 0 : cover.width + ThemeService.spacingMd
        width: parent.width - x
        height: Math.round(parent.height * (root.size === "large" ? 0.35 : 0.6))
        anchors.bottom: parent.bottom
        opacity: 0.45
        property size size: Qt.size(width, height)
        property real base: 2
        property real amp: height * 0.8
        property vector4d color: Qt.vector4d(accentColor.r, accentColor.g, accentColor.b, 1)
        property vector4d v0: root.four(0)
        property vector4d v1: root.four(4)
        property vector4d v2: root.four(8)
        property vector4d v3: root.four(12)
        property vector4d v4: root.four(16)
        property vector4d v5: root.four(20)
        fragmentShader: `file://${Quickshell.shellPath("assets/shaders/tilewave.frag.qsb")}`
    }

    TextLabel {
        visible: root.player === null
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        size: root.narrow ? "sm" : "normal"
        text: TranslationService.tr("media.none")
    }

    // The tile's content area.
    Item {
        id: area

        visible: root.player !== null
        width: parent.width
        height: parent.height

        // The text goes below the cover one cell wide and at 2×2.
        readonly property bool stacked: root.size === "tall" || root.size === "large"
        readonly property real coverSide: root.size === "small" ? Math.min(area.width, area.height)
            : root.size === "tall" ? area.width
            : root.size === "large" ? Math.min(area.width, area.height - info.height - ThemeService.spacingSm)
            : area.height

        CoverArt {
            id: cover

            x: root.size === "small" || area.stacked ? (area.width - width) / 2 : 0
            width: Math.max(0, area.coverSide)
            height: width
            radius: ThemeService.radius
            source: root.player?.artUrl ?? ""
        }

        // 1×1: play and pause over the cover.
        IconButton {
            visible: root.size === "small"
            anchors.centerIn: cover
            icon: root.button.icon
            enabled: root.button.enabled
            label: TranslationService.tr(`media.${root.button.action}`)
            onClicked: MediaService.togglePlaying("")
        }

        Column {
            id: info

            visible: root.size !== "small"
            x: area.stacked ? 0 : cover.width + ThemeService.spacingMd
            // Beside the cover: centred on it.
            y: area.stacked ? cover.height + ThemeService.spacingSm : Math.max(0, Math.round((cover.height - info.height) / 2))
            width: area.stacked ? area.width : area.width - cover.width - ThemeService.spacingMd
            spacing: 2

            TextLabel {
                width: parent.width
                text: root.player?.title || TranslationService.tr("media.untitled")
                size: root.size === "large" ? "lg" : "normal"
                font.bold: true
                horizontalAlignment: root.size === "large" ? Text.AlignHCenter : Text.AlignLeft
                wrapMode: Text.Wrap
                maximumLineCount: root.size === "tall" ? 2 : 1
                elide: Text.ElideRight
            }

            TextLabel {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                horizontalAlignment: root.size === "large" ? Text.AlignHCenter : Text.AlignLeft
                size: "sm"
                text: Logic.subtitle(root.player)
            }

            Row {
                id: controls

                x: root.size === "large" ? Math.round((parent.width - width) / 2) : 0
                spacing: 2

                IconButton {
                    visible: root.size !== "tall" || area.width >= 120
                    icon: "previous"
                    iconSize: "md"
                    enabled: Logic.canGo(root.player, "previous")
                    label: TranslationService.tr("media.previous")
                    onClicked: MediaService.previous("")
                }

                IconButton {
                    icon: root.button.icon
                    iconSize: "md"
                    enabled: root.button.enabled
                    label: TranslationService.tr(`media.${root.button.action}`)
                    onClicked: MediaService.togglePlaying("")
                }

                IconButton {
                    icon: "next"
                    iconSize: "md"
                    enabled: Logic.canGo(root.player, "next")
                    label: TranslationService.tr("media.next")
                    onClicked: MediaService.next("")
                }
            }

            // The playback line (2×2 and 4×1).
            Column {
                id: line

                visible: root.showsLine
                width: parent.width
                spacing: 2

                Meter {
                    width: parent.width
                    highAt: 2
                    animated: false
                    value: root.progress?.level ?? 0
                }

                Item {
                    width: parent.width
                    height: elapsed.height

                    TextLabel {
                        id: elapsed

                        size: "sm"
                        tone: "muted"
                        mono: true
                        text: root.progress?.position ?? ""
                    }

                    TextLabel {
                        anchors.right: parent.right
                        size: "sm"
                        tone: "muted"
                        mono: true
                        text: root.progress?.length ?? ""
                    }
                }
            }
        }
    }
}
