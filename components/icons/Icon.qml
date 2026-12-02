import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services.theme
import "iconLogic.js" as Logic

// Themed icon from assets/icons/.
//
// Properties:
//   name:  icon name (iconLogic.js). An unknown one shows "unknown" and logs a
//          warning; "" shows nothing.
//   size:  "sm" | "normal" (default) | "lg" | "xl", relative to the text size.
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

    readonly property string shownName: root.name === "" || Logic.isName(root.name) ? root.name : Logic.FALLBACK
    readonly property int pixelSize: Logic.pixelSize(root.size, ThemeService.textSize)

    implicitWidth: root.pixelSize
    implicitHeight: root.pixelSize

    Accessible.role: Accessible.Graphic
    Accessible.name: root.label
    Accessible.ignored: root.label === ""

    Image {
        id: image

        anchors.fill: parent
        source: root.shownName === "" ? "" : `file://${Quickshell.shellPath("assets/icons")}/${root.shownName}.svg`
        sourceSize: Qt.size(root.pixelSize, root.pixelSize)
        fillMode: Image.PreserveAspectFit
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: image
        visible: root.shownName !== ""
        colorization: 1
        colorizationColor: ThemeService[Logic.toneToken(root.tone)]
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
