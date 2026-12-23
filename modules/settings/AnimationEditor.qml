pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.components.buttons
import qs.components.controls
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "../../services/hyprland/hyprlandOptionLogic.js" as Logic

// Hyprland's animations (P5-031, settings field kind "hyprlandAnimations"):
// each on or off, and one at a time opened to change its duration, curve and
// style. "Hyprland" leaves its own. Applied at once by HyprlandOptionService.
Column {
    id: root

    property string openLeaf: ""

    spacing: ThemeService.spacingMd
    topPadding: ThemeService.spacingSm

    // "popin 80%" as the user reads it; a style without a name as it is.
    function styleText(style: string): string {
        if (style === "")
            return TranslationService.tr("settings.animation.automatic");
        const known = Logic.ANIMATIONS.some(a => a.styles.includes(style));
        return known ? TranslationService.tr(`settings.animation.style.${style}`) : style;
    }

    Repeater {
        model: Logic.ANIMATIONS

        AnimationRow {}
    }

    component Title: TextLabel {
        size: "sm"
        tone: "muted"
    }

    component AnimationRow: Column {
        id: entry

        required property var modelData
        readonly property string leaf: entry.modelData.leaf
        readonly property string name: TranslationService.tr(`settings.animation.${entry.leaf}`)
        readonly property var animation: HyprlandOptionService.animation(entry.leaf)
        readonly property bool own: !HyprlandOptionService.isAnimationSet(entry.leaf)
        readonly property bool open: root.openLeaf === entry.leaf
        property string error: ""

        function change(value: var) {
            const key = HyprlandOptionService.setAnimation(entry.leaf, value);
            entry.error = key === "" ? "" : TranslationService.tr(key);
        }

        width: root.width
        spacing: ThemeService.spacingSm

        Item {
            width: parent.width
            height: Math.max(names.height, buttons.height)

            Column {
                id: names

                anchors.left: parent.left
                anchors.right: buttons.left
                anchors.rightMargin: ThemeService.spacingMd
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    text: entry.name
                }

                Title {
                    width: parent.width
                    elide: Text.ElideRight
                    text: !entry.animation.enabled ? TranslationService.tr("settings.animation.off")
                        : [`${Math.round(entry.animation.speed * 100)} ms`, entry.animation.bezier].concat(entry.animation.style === "" ? [] : [root.styleText(entry.animation.style)]).join(" · ")
                }
            }

            Row {
                id: buttons

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: ThemeService.spacingSm

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.animation.enabled
                    text: TranslationService.tr(entry.open ? "settings.animation.done" : "settings.animation.change")
                    Accessible.description: entry.name
                    onClicked: root.openLeaf = entry.open ? "" : entry.leaf
                }

                TextLabel {
                    id: ownBold

                    visible: false
                    font.bold: true
                    text: TranslationService.tr("settings.own")
                }

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    width: ownBold.implicitWidth + 2 * ThemeService.spacingMd
                    emphasized: entry.own
                    text: TranslationService.tr("settings.own")
                    Accessible.description: entry.own ? TranslationService.tr("settings.ownActive") : entry.name
                    onClicked: if (!entry.own) HyprlandOptionService.resetAnimation(entry.leaf)
                }

                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    label: entry.name
                    checked: entry.animation.enabled
                    onRequested: value => entry.change({ enabled: value })
                }
            }
        }

        TextLabel {
            visible: entry.error !== ""
            size: "sm"
            color: ThemeService.error
            text: entry.error
        }

        Loader {
            id: details

            active: entry.open && entry.animation.enabled
            visible: details.active
            width: parent.width

            sourceComponent: Details {
                width: details.width
                row: entry
            }
        }
    }

    component Details: Column {
        id: panel

        required property AnimationRow row
        readonly property var animation: panel.row.animation
        // 100 ms to 3 s, in steps of 100 ms (Hyprland counts in 100 ms).
        readonly property int most: 30
        readonly property var points: HyprlandOptionService.curves.find(c => c.name === panel.animation.bezier)?.points ?? null

        spacing: ThemeService.spacingSm

        Title {
            text: TranslationService.tr("settings.animation.speed")
        }

        Row {
            spacing: ThemeService.spacingMd

            Slider {
                id: speed

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 18)
                label: TranslationService.tr("settings.animation.speed")
                step: 1 / (panel.most - 1)
                value: Math.max(0, Math.min(1, (panel.animation.speed - 1) / (panel.most - 1)))
                onCommitted: v => panel.row.change({ speed: Math.round(1 + v * (panel.most - 1)) })
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                text: `${Math.round(1 + speed.target * (panel.most - 1)) * 100} ms`
            }
        }

        Title {
            text: TranslationService.tr("settings.animation.curve")
        }

        Row {
            width: parent.width
            spacing: ThemeService.spacingMd

            CurveDrawing {
                id: drawing

                points: panel.points ?? [0, 0, 1, 1]
                visible: panel.points !== null
            }

            ChoiceChips {
                width: parent.width - (drawing.visible ? drawing.width + parent.spacing : 0)
                options: HyprlandOptionService.curves.map(c => ({ value: c.name, text: c.name }))
                selected: panel.animation.bezier
                onChosen: value => panel.row.change({ bezier: value })
            }
        }

        Title {
            visible: styles.visible
            text: TranslationService.tr("settings.animation.style")
        }

        ChoiceChips {
            id: styles

            readonly property var all: panel.row.modelData.styles

            visible: styles.all.length > 0
            width: parent.width
            options: [""].concat(styles.all, panel.animation.style !== "" && !styles.all.includes(panel.animation.style) ? [panel.animation.style] : [])
                .map(s => ({ value: s, text: root.styleText(s) }))
            selected: panel.animation.style
            onChosen: value => panel.row.change({ style: value })
        }
    }

    // How the curve moves from start to end: time to the right, the way
    // travelled upwards; it can go past both ends (half as much again).
    component CurveDrawing: Rectangle {
        id: box

        property var points: [0, 0, 1, 1]

        function px(x: real): real {
            return ThemeService.spacingSm + x * (box.width - 2 * ThemeService.spacingSm);
        }

        function py(y: real): real {
            return box.height * (0.75 - y * 0.5);
        }

        width: Math.round(ThemeService.textSize * 5)
        height: width
        radius: ThemeService.radius
        color: ThemeService.surfaceHovered
        clip: true

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: ThemeService.primary
                strokeWidth: 2
                fillColor: "transparent"
                startX: box.px(0)
                startY: box.py(0)

                PathCubic {
                    control1X: box.px(box.points[0])
                    control1Y: box.py(box.points[1])
                    control2X: box.px(box.points[2])
                    control2Y: box.py(box.points[3])
                    x: box.px(1)
                    y: box.py(1)
                }
            }
        }
    }
}
