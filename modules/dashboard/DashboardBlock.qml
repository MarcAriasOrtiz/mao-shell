pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.components.controls
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.theme

// A block of the General Dashboard: an elevated card with an icon and a title.
// Hovering only highlights it; a click (or Enter/Space when focused) emits
// clicked(), which opens its detail. The content goes inside, below the title.
//
// Properties: icon, title, clickable (default true), showHeader (default
// true; without it the content starts at the top), size and screen (as a
// tile, set by GeneralView), backdrop (a picture under the content), note
// (muted, after the title). Given a height, content
// that does not fit is cut at the card's padding.
Item {
    id: root

    property string icon: ""
    property string title: ""
    // A muted note after the title, such as what a block uses (P5-026).
    property string note: ""
    // A line under the title (cut to the tile's width), such as the name of
    // what the pointer is over. With `subtitleRoom` its line is kept even
    // while empty, so the content does not move when it appears.
    property string subtitle: ""
    property bool subtitleRoom: false
    property bool clickable: true
    property bool showHeader: true
    // As a tile of the main view (P5-024): its size ("small", "wide" or
    // "large") and the panel's monitor.
    property string size: "wide"
    // Its size in grid cells (width, height).
    property size cells: Qt.size(2, 1)
    // Drawn over the card's colour and under the content, cut to its round
    // corners (a tile's picture background, such as a blurred cover).
    property Component backdrop: null
    // Its options (dashboardLogic.optionsOf), set by GeneralView.
    property var options: ({})
    // A filled card, or transparent (the tile's `card` option or the
    // panel's background, set by GeneralView).
    property bool filled: true
    // One cell wide ("small" or "tall").
    readonly property bool narrow: root.size === "small" || root.size === "tall"
    property string screen: ""
    default property alias content: inner.data
    // Centres the content vertically in the room the tile has (for content
    // that does not fill the tile itself).
    property bool centerContent: false
    // Its organic shape (P5-024 step 8, set by GeneralView): the seed that
    // makes it its own and where its slow movement is (0..2π).
    property real shapeSeed: 0
    property real shapePhase: 0
    // The room for the content, below the title.
    readonly property real areaWidth: body.width
    readonly property real areaHeight: body.height

    // How many rows of `rowHeight` with `spacing` between them fit in the
    // room left after `used` pixels.
    function rowsThatFit(rowHeight: real, spacing: real, used: real): int {
        if (!(rowHeight > 0))
            return 0;
        return Math.max(0, Math.floor((body.height - used + spacing) / (rowHeight + spacing)));
    }

    signal clicked()

    implicitHeight: body.y + inner.childrenRect.height + ThemeService.spacingMd
    activeFocusOnTab: root.clickable

    Accessible.role: root.clickable ? Accessible.Button : Accessible.Grouping
    Accessible.name: root.title
    Accessible.onPressAction: root.clicked()

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    TileShape {
        id: background

        anchors.fill: parent
        seed: root.shapeSeed
        phase: root.shapePhase
        fill: pointer.containsMouse && root.clickable ? ThemeService.surfaceHovered
            : root.filled ? ThemeService.surfaceElevated : Qt.alpha(ThemeService.surfaceElevated, 0)

        Behavior on fill {
            ColorFade {}
        }
    }

    Item {
        anchors.fill: parent
        visible: root.backdrop !== null
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: backdropMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Loader {
            anchors.fill: parent
            sourceComponent: root.backdrop
        }
    }

    TileShape {
        id: backdropMask

        anchors.fill: parent
        seed: root.shapeSeed
        phase: root.shapePhase
        fill: "white"
        visible: false
        layer.enabled: root.backdrop !== null
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius
    }

    Row {
        id: header

        x: ThemeService.spacingMd
        y: ThemeService.spacingMd
        height: root.showHeader ? implicitHeight : 0
        visible: root.showHeader
        spacing: ThemeService.spacingSm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: "sm"
            tone: "muted"
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            size: "sm"
            tone: "muted"
        }

        TextLabel {
            id: noteLabel

            anchors.verticalCenter: parent.verticalCenter
            visible: root.note !== ""
            // Cut where the tile ends (and before the arrow).
            width: Math.max(0, Math.min(implicitWidth, root.width - header.x - noteLabel.x - ThemeService.spacingMd
                - (root.clickable ? ThemeService.textSize * 1.5 : 0)))
            elide: Text.ElideRight
            opacity: 0.7
            text: `· ${root.note}`
            size: "sm"
            tone: "muted"
        }
    }

    TextLabel {
        id: subtitleLabel

        readonly property bool shown: root.showHeader && (root.subtitleRoom || root.subtitle !== "")

        x: ThemeService.spacingMd
        y: header.y + header.height + 2
        width: root.width - 2 * ThemeService.spacingMd
        height: subtitleLabel.shown ? implicitHeight : 0
        visible: subtitleLabel.shown
        elide: Text.ElideRight
        text: root.subtitle
        font.bold: true
    }

    Icon {
        visible: root.clickable && root.showHeader
        anchors.right: parent.right
        anchors.rightMargin: ThemeService.spacingMd
        anchors.verticalCenter: header.verticalCenter
        name: "chevron-right"
        size: "sm"
        tone: "muted"
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Item {
        id: body

        x: ThemeService.spacingMd
        y: root.showHeader ? (subtitleLabel.shown ? subtitleLabel.y + subtitleLabel.height : header.y + header.height) + ThemeService.spacingMd : ThemeService.spacingMd
        width: root.width - 2 * ThemeService.spacingMd
        height: Math.max(0, root.height - body.y - ThemeService.spacingMd)
        clip: inner.used > body.height

        Item {
            id: inner

            // The bottom of the visible content (childrenRect counts hidden
            // children too).
            readonly property real used: {
                let bottom = 0;
                for (const child of inner.children) {
                    if (child.visible)
                        bottom = Math.max(bottom, child.y + child.height);
                }
                return bottom;
            }

            y: root.centerContent ? Math.max(0, Math.round((body.height - inner.used) / 2)) : 0
            width: body.width
            height: root.centerContent ? inner.used : body.height
        }
    }
}
