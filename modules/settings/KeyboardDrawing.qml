pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.theme
import "keyboardDrawings.js" as Drawings

// A drawing of a keyboard layout (P5-029): its character keys with their
// labels, the other keys plain, ISO or ANSI shape; 15 key widths across.
// Nothing is drawn for a layout without a drawing (`available` false).
//
// Properties: layout, variant.
Item {
    id: root

    property string layout: ""
    property string variant: ""
    readonly property var rows: Drawings.keys(Drawings.drawingOf(root.layout, root.variant))
    readonly property bool available: root.rows.length > 0
    readonly property real gap: Math.max(2, Math.round(root.width / 220))
    readonly property real unit: (root.width + root.gap) / 15

    implicitHeight: root.available ? Math.round(5 * root.unit * 0.92) : 0

    Accessible.role: Accessible.Graphic
    Accessible.name: root.rows.slice(0, 4).map(r => r.filter(k => !k.mod).map(k => k.label).join(" ")).join(", ")

    Column {
        visible: root.available
        spacing: root.gap

        Repeater {
            model: root.rows

            Row {
                id: keyRow

                required property var modelData

                spacing: root.gap

                Repeater {
                    model: keyRow.modelData

                    Rectangle {
                        id: key

                        required property var modelData

                        width: Math.round((key.modelData?.w ?? 1) * root.unit - root.gap)
                        height: Math.round(root.unit * 0.92 - root.gap)
                        radius: Math.max(3, Math.round(root.unit / 8))
                        color: (key.modelData?.mod ?? false) ? ThemeService.surface : ThemeService.surfaceHovered
                        border.width: 1
                        border.color: ThemeService.border

                        TextLabel {
                            anchors.centerIn: parent
                            size: "sm"
                            tone: (key.modelData?.mod ?? false) ? "muted" : "normal"
                            font.bold: !(key.modelData?.mod ?? false)
                            font.pixelSize: Math.max(8, Math.round(root.unit * ((key.modelData?.mod ?? false) ? 0.28 : 0.42)))
                            text: key.modelData?.label ?? ""
                        }
                    }
                }
            }
        }
    }
}
