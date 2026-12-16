pragma ComponentBehavior: Bound

import QtQuick
import qs.services.theme
import qs.services.focus

// A corner grip to resize the item it sits in (P5-024): six dots in a
// triangle pointing into `corner`. It does not resize anything itself; it
// reports how far the pointer has moved since the press, already turned so
// that a positive value means "bigger".
//
// Properties:
//   corner: "bottomLeft", "bottomRight", "topLeft" or "topRight".
//   label:  accessible name.
// Signals:
//   started()                  a drag began.
//   dragged(grow: point)       pixels to add to the size at the press.
//   finished()                 the drag ended.
//   stepped(grow: point)       a key press: arrows by 20 px, 80 with Shift
//                              (Left/Right change the width, Up/Down the
//                              height, in the grip's direction).
//   reset()                    double click or Home: back to the default size.
Item {
    id: root

    property string corner: "bottomRight"
    property string label: ""

    readonly property int sx: root.corner.endsWith("Left") ? -1 : 1
    readonly property int sy: root.corner.startsWith("top") ? -1 : 1
    readonly property bool active: drag.active

    signal started()
    signal dragged(point grow)
    signal finished()
    signal stepped(point grow)
    signal reset()

    width: Math.round(24 * ThemeService.uiScale)
    height: Math.round(24 * ThemeService.uiScale)
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: root.label

    // Dots: three on the corner's row, two above, one in the corner's
    // diagonal, mirrored for each corner.
    Repeater {
        model: [[2, 2], [1, 2], [0, 2], [2, 1], [1, 1], [2, 0]]

        delegate: Rectangle {
            required property var modelData

            readonly property real step: 6

            width: 3
            height: 3
            radius: 1.5
            color: root.activeFocus && FocusService.keyboard || hover.hovered || drag.active ? ThemeService.text : ThemeService.textMuted
            opacity: root.activeFocus && FocusService.keyboard || hover.hovered || drag.active ? 1 : 0.6
            x: root.sx > 0 ? 4 + modelData[0] * step : root.width - 7 - modelData[0] * step
            y: root.sy > 0 ? 4 + modelData[1] * step : root.height - 7 - modelData[1] * step
        }
    }

    HoverHandler {
        id: hover

        cursorShape: (root.sx > 0) === (root.sy > 0) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
    }

    DragHandler {
        id: drag

        target: null
        onActiveChanged: {
            if (drag.active) {
                root.forceActiveFocus();
                root.started();
            } else {
                root.finished();
            }
        }
        onCentroidChanged: {
            if (!drag.active)
                return;
            const d = Qt.point(drag.centroid.scenePosition.x - drag.centroid.scenePressPosition.x,
                drag.centroid.scenePosition.y - drag.centroid.scenePressPosition.y);
            root.dragged(Qt.point(root.sx * d.x, root.sy * d.y));
        }
    }

    TapHandler {
        onDoubleTapped: root.reset()
    }

    Keys.onPressed: event => {
        const step = (event.modifiers & Qt.ShiftModifier) ? 80 : 20;
        let grow = null;
        if (event.key === Qt.Key_Left)
            grow = Qt.point(-root.sx * step, 0);
        else if (event.key === Qt.Key_Right)
            grow = Qt.point(root.sx * step, 0);
        else if (event.key === Qt.Key_Up)
            grow = Qt.point(0, -root.sy * step);
        else if (event.key === Qt.Key_Down)
            grow = Qt.point(0, root.sy * step);
        else if (event.key === Qt.Key_Home) {
            root.reset();
            event.accepted = true;
            return;
        }
        if (grow !== null) {
            root.stepped(grow);
            event.accepted = true;
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: ThemeService.radiusSm
    }
}
