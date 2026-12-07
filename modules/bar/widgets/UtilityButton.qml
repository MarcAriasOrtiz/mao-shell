import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.theme

// Shared body of the quick utility widgets (P5-008): an icon, an optional
// short text and an optional second icon (a state badge), a left and a right
// click. States are told by the icon's shape (the widget picks another
// icon), the tone only adds to it. `shown: false` takes no space, for a
// utility whose tool is missing.
Item {
    id: root

    property bool vertical: false
    property bool shown: true
    property string icon: ""
    property string badge: ""
    property string text: ""
    // "primary" while the utility is on.
    property string tone: "normal"
    property string label: ""
    // false: clicks are left to WidgetHost (a widget whose click pins its panel).
    property bool takesClicks: true

    signal clicked()
    signal rightClicked()

    width: root.shown ? grid.implicitWidth + 8 : 0
    height: root.shown ? grid.implicitHeight + 8 : 0
    clip: !root.shown

    Accessible.role: Accessible.Button
    Accessible.name: root.label
    Accessible.onPressAction: root.clicked()

    Grid {
        id: grid

        anchors.centerIn: parent
        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            visible: root.icon !== ""
            name: root.icon
            size: "md"
            tone: root.tone
        }

        TextLabel {
            visible: root.text !== ""
            text: root.text
            mono: true
            size: "sm"
        }

        Icon {
            visible: root.badge !== ""
            name: root.badge
            size: "sm"
            tone: "muted"
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.shown && root.takesClicks
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? root.rightClicked() : root.clicked()
    }
}
