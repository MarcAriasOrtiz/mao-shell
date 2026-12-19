import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.applications
import qs.services.theme

// One result (an application, a setting, a file, an action or a clipboard item): icon, name and description. Signals: launched() - click;
// pointed() - the pointer moved over it (not when the list scrolls below it).
// `entrance`: set when it is created; true slides and fades it in after the
// rows above it (the launcher opened or changed mode), false only brightens it
// quickly (new results while typing). P5-005.
Item {
    id: root

    required property var modelData
    required property int index

    signal launched()
    signal pointed()

    property bool entrance: false
    // The user's sizes for the text and the icon (Settings → Launcher).
    property real textScaling: 1
    property real iconScaling: 1

    transform: Translate {
        id: shift
    }

    Component.onCompleted: {
        if (!ThemeService.moving)
            return;
        root.opacity = root.entrance ? 0 : 0.5;
        shift.y = root.entrance ? ThemeService.spacingMd : 0;
        appearPause.duration = Math.min(root.index, 8) * (root.entrance ? ThemeService.staggerDelay : 0);
        appearFade.duration = root.entrance ? ThemeService.durationNormal : ThemeService.durationFast;
        appear.start();
    }

    SequentialAnimation {
        id: appear

        PauseAnimation {
            id: appearPause
        }
        ParallelAnimation {
            NumberAnimation {
                id: appearFade

                target: root
                property: "opacity"
                to: 1
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: shift
                property: "y"
                to: 0
                duration: appearFade.duration
                easing.type: Easing.OutCubic
            }
        }
    }

    // Everything but applications (settings, files, actions, clipboard items)
    // uses the shell's own icons.
    readonly property bool symbolic: ["setting", "file", "action", "custom", "clip"].includes(root.modelData.kind)
    readonly property string imageSource: root.symbolic ? "" : root.modelData.iconUrl !== undefined ? root.modelData.iconUrl
        : ApplicationService.iconSource(root.modelData.icon)

    width: ListView.view?.width ?? 0

    Accessible.role: Accessible.ListItem
    Accessible.name: root.modelData.name
    Accessible.description: root.modelData.description
    Accessible.onPressAction: root.launched()

    Item {
        id: icon

        anchors.left: parent.left
        anchors.leftMargin: ThemeService.spacingMd
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(ThemeService.textSize * 2 * root.iconScaling)
        height: width

        Image {
            id: image

            anchors.fill: parent
            source: root.imageSource
            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }

        Icon {
            anchors.centerIn: parent
            visible: root.imageSource === "" || image.status === Image.Error
            name: root.symbolic ? root.modelData.icon : "app"
            size: "lg"
            scaling: root.iconScaling
            tone: root.symbolic ? "normal" : "muted"
        }
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: ThemeService.spacingMd
        anchors.right: parent.right
        anchors.rightMargin: ThemeService.spacingMd
        anchors.verticalCenter: parent.verticalCenter

        TextLabel {
            width: parent.width
            elide: Text.ElideMiddle
            maximumLineCount: 1
            font.pixelSize: Math.round(ThemeService.textSize * root.textScaling)
            text: root.modelData.name
        }

        TextLabel {
            width: parent.width
            visible: text !== ""
            text: root.modelData.description
            size: "sm"
            font.pixelSize: Math.round(ThemeService.textSizeSm * root.textScaling)
            tone: "muted"
            maximumLineCount: 1
        }
    }

    MouseArea {
        property point last: Qt.point(-1, -1)

        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.launched()
        onEntered: last = Qt.point(-1, -1)
        onPositionChanged: mouse => {
            const p = mapToGlobal(mouse.x, mouse.y);
            if (last.x !== -1 && (p.x !== last.x || p.y !== last.y))
                root.pointed();
            last = p;
        }
    }
}
