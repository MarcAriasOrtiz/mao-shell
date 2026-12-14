import Quickshell
import QtQuick
import qs.services.theme

// The organic shape of a General Dashboard tile (P5-024 step 8): a rounded
// rectangle with soft, irregular bends on its edges (assets/shaders/
// organic.frag), filled with `fill`. `seed` makes the shape its own; `phase`
// (0..2π) moves the bends, slowly, while GeneralView runs it. The bends stay
// inside the item. Nothing is drawn when the fill is fully transparent.
ShaderEffect {
    id: root

    property color fill: "transparent"
    property real seed: 0
    property real phase: 0

    readonly property size size: Qt.size(root.width, root.height)
    readonly property real radius: ThemeService.radius
    readonly property real amplitude: Math.max(2, Math.round(ThemeService.spacingSm * 0.6))
    readonly property vector4d color: Qt.vector4d(root.fill.r * root.fill.a, root.fill.g * root.fill.a,
        root.fill.b * root.fill.a, root.fill.a)

    visible: root.fill.a > 0
    blending: true
    fragmentShader: `file://${Quickshell.shellPath("assets/shaders/organic.frag.qsb")}`
}
