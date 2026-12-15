import QtQuick
import QtQuick.Effects
import qs.services.theme
import "iconLogic.js" as Logic

// Themed icon from assets/icons/, or the user's replacement (IconService).
//
// Properties:
//   name:  icon name (iconLogic.js). An unknown one shows "unknown" and logs a
//          warning; "" shows nothing.
//   size:  "sm" | "normal" (default) | "md" (bar) | "lg" | "xl", relative to ThemeService.iconSize (the interface scale).
//   scaling: 1 (default), multiplies the size.
//   tone:  "normal" (default) | "muted" | "disabled" | "primary" | "accent" |
//          "success" | "warning" | "error".
//   label: accessible name. Empty (default) for a decorative icon, which
//          assistive technologies ignore.
//
// States use different icons (volume / volume-muted), never only another tone.
Item {
    id: root

    property string name: ""
    property string size: "normal"
    property string tone: "normal"
    property string label: ""
    // Multiplies the size (user scales, such as the launcher's).
    property real scaling: 1

    readonly property string shownName: root.name === "" || Logic.isName(root.name) ? root.name : Logic.FALLBACK
    readonly property int pixelSize: Math.round(Logic.pixelSize(root.size, ThemeService.iconSize) * root.scaling)

    implicitWidth: root.pixelSize
    implicitHeight: root.pixelSize

    Accessible.role: Accessible.Graphic
    Accessible.name: root.label
    Accessible.ignored: root.label === ""

    Image {
        id: image

        anchors.fill: parent
        source: root.shownName === "" ? "" : IconService.source(root.shownName)
        sourceSize: Qt.size(root.pixelSize, root.pixelSize)
        fillMode: Image.PreserveAspectFit
        visible: false
        layer.enabled: true
    }

    Rectangle {
        id: fill

        anchors.fill: parent
        color: ThemeService[Logic.toneToken(root.tone)]
        visible: false
        layer.enabled: true
    }

    // Only the shape of the drawing is used, so its own colours do not matter.
    MultiEffect {
        anchors.fill: parent
        source: fill
        visible: root.shownName !== ""
        maskEnabled: true
        maskSource: image
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    LoggingCategory {
        id: log
        name: "mao.components.icons"
        defaultLogLevel: LoggingCategory.Info
    }

    function validate() {
        if (root.name !== "" && !Logic.isName(root.name))
            console.warn(log, `Icon: unknown icon "${root.name}"`);
    }

    onNameChanged: root.validate()
    Component.onCompleted: root.validate()
}
