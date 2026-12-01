import QtQuick
import qs.services.theme

// Themed surface container: the background every panel, card and popup is
// built on. Colour, radius and padding come from ThemeService tokens.
//
// Properties (in addition to Rectangle's own):
//   elevated:    false (default) uses `surface`; true uses `surfaceElevated`,
//                for a surface that sits on top of another one.
//   bordered:    false (default). true draws a 1 px hairline in `border`.
//   translucent: false (default). true applies `surfaceOpacity` to the
//                background only, so the content stays opaque. High-contrast
//                mode makes `surfaceOpacity` 1, so the surface becomes opaque.
//   padding:     space between the edge and the content, default `spacingMd`.
//   radius:      default `radius`.
//
// Children are placed in a content area inset by `padding`. Without an explicit
// size, the surface takes the size of its children's bounding box plus padding;
// in that case children must size themselves (or use a layout) instead of
// anchoring to fill the surface, which would be circular.
Rectangle {
    id: root

    property bool elevated: false
    property bool bordered: false
    property bool translucent: false
    property int padding: ThemeService.spacingMd

    default property alias content: contentArea.data

    readonly property color baseColor: root.elevated ? ThemeService.surfaceElevated : ThemeService.surface

    color: root.translucent ? Qt.rgba(root.baseColor.r, root.baseColor.g, root.baseColor.b, ThemeService.surfaceOpacity) : root.baseColor
    radius: ThemeService.radius
    border.width: root.bordered ? 1 : 0
    border.color: ThemeService.border

    implicitWidth: contentArea.childrenRect.width + 2 * root.padding
    implicitHeight: contentArea.childrenRect.height + 2 * root.padding

    Item {
        id: contentArea

        anchors.fill: parent
        anchors.margins: root.padding
    }
}
