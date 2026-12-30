pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
import qs.services.config
import qs.services.system
import qs.services.theme
import "../../services/system/cleanupLogic.js" as Logic

// The map of what can be freed (COMPONENT_SPECS.md §42, P7-001): small
// squares, each `unit` bytes, in the colour of its category. The squares of
// `highlighted` stand out from the others; while cleaning they disappear with
// what is removed. hoveredId: the category under the pointer, or "".
Item {
    id: root

    // [{ id, bytes }], in the order drawn.
    property var items: []
    property string highlighted: ""
    readonly property string hoveredId: pointer.containsMouse ? root.at(pointer.mouseX, pointer.mouseY) : ""
    readonly property int columns: 28
    readonly property real gap: Math.max(2, Math.round(ThemeService.spacingSm * 0.75))
    // From one square to the next: the columns fill the width.
    readonly property real pitch: (root.width + root.gap) / root.columns
    readonly property real cell: Math.max(2, Math.floor(root.pitch) - root.gap)
    // One value: see Logic.map.
    readonly property var drawn: Logic.map(root.items, root.columns * 19)
    readonly property real unit: root.drawn.unit
    readonly property var squares: root.drawn.squares

    function at(x: real, y: real): string {
        const column = Math.floor(x / root.pitch);
        return column < 0 || column >= root.columns ? "" : root.squares[Math.floor(y / root.pitch) * root.columns + column]?.id ?? "";
    }

    function colorOf(id: string): color {
        return ThemeService.categoryColors[Logic.COLOUR_ORDER.indexOf(id)] ?? ThemeService.primary;
    }

    implicitHeight: Math.max(0, Math.ceil(root.squares.length / root.columns) * root.pitch - root.gap)

    Accessible.role: Accessible.Graphic
    Accessible.name: TranslationService.tr("cleanup.map")

    Repeater {
        model: root.squares

        Item {
            id: square

            required property var modelData
            required property int index

            x: Math.round((square.index % root.columns) * root.pitch)
            y: Math.round(Math.floor(square.index / root.columns) * root.pitch)
            width: root.cell
            height: root.cell

            // What stays in its place once it is gone.
            Rectangle {
                anchors.fill: parent
                radius: Math.round(width / 4)
                color: "transparent"
                border.width: 1
                border.color: ThemeService.surfaceHovered
                visible: full.opacity < 1 && full.gone
            }

            Rectangle {
                id: full

                readonly property bool gone: (CleanupService.left[square.modelData.id] ?? 1) <= square.modelData.keep

                anchors.fill: parent
                radius: Math.round(width / 4)
                color: root.colorOf(square.modelData.id)
                opacity: full.gone ? 0 : root.highlighted !== "" && root.highlighted !== square.modelData.id ? 0.35 : 1

                Behavior on opacity {
                    enabled: ThemeService.moving

                    FadeAnimation {}
                }
            }
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }
}
