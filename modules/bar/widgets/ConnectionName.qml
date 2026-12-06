import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.network
import qs.services.panels
import qs.services.theme

// A connection's name. Hovering shows that it can be changed, and a click (or
// Enter) edits it: an alias of mao-shell; the connection itself is not changed.
//
// Properties: aliasId, original (the real name), label (muted text beside it),
// nameFirst: false (default) puts the label first, true the name.
Item {
    id: root

    property string aliasId: ""
    property string original: ""
    property string label: ""
    property bool nameFirst: false
    property bool editing: false

    readonly property string shown: NetworkService.displayName(root.aliasId, root.original)

    implicitHeight: root.editing ? field.implicitHeight : texts.height

    function edit() {
        if (PanelService.mode === "hover")
            PanelService.open(PanelService.activeName, PanelService.activeScreen, "pinned");
        field.text = root.shown;
        root.editing = true;
        Qt.callLater(root.takeFocus);
    }

    // Later: the panel takes the focus first when it is pinned.
    function takeFocus() {
        field.forceActiveFocus();
        field.selectAll();
    }

    function save() {
        NetworkService.setAlias(root.aliasId, field.text, root.original);
        root.editing = false;
    }

    onAliasIdChanged: root.editing = false

    Item {
        id: texts

        visible: !root.editing
        width: parent.width
        height: first.height + ThemeService.spacingSm

        readonly property TextLabel nameText: root.nameFirst ? first : last

        Rectangle {
            id: target

            // Around the name, which stays aligned with the other rows.
            x: texts.nameText.x - ThemeService.spacingSm
            width: texts.nameText.width + 2 * ThemeService.spacingSm
            height: parent.height
            radius: ThemeService.radiusSm
            color: pointer.containsMouse ? ThemeService.surfaceHovered : "transparent"
            border.width: pointer.containsMouse ? 1 : 0
            border.color: ThemeService.border
            activeFocusOnTab: !root.editing

            Accessible.role: Accessible.Button
            Accessible.name: root.shown
            Accessible.description: TranslationService.tr("network.rename")
            Accessible.onPressAction: root.edit()

            Keys.onPressed: event => {
                if (!event.isAutoRepeat && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
                    event.accepted = true;
                    root.edit();
                }
            }

            FocusRing {
                shown: target.activeFocus
                radius: target.radius
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.edit()
            }
        }

        TextLabel {
            id: first

            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.6)
            text: root.nameFirst ? root.shown : root.label
            tone: root.nameFirst ? "normal" : "muted"
        }

        TextLabel {
            id: last

            x: parent.width - width
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - first.width - ThemeService.spacing)
            elide: Text.ElideMiddle
            text: root.nameFirst ? root.label : root.shown
            tone: root.nameFirst ? "muted" : "normal"
        }
    }

    TextField {
        id: field

        visible: root.editing
        anchors.left: parent.left
        anchors.right: accept.left
        anchors.rightMargin: ThemeService.spacingSm
        maximumLength: 64
        placeholder: TranslationService.tr("network.renameHint")
        label: TranslationService.tr("network.rename")
        onAccepted: root.save()
    }

    IconButton {
        id: accept

        anchors.right: cancel.left
        anchors.verticalCenter: field.verticalCenter
        visible: root.editing
        icon: "check"
        iconSize: "normal"
        label: TranslationService.tr("network.rename")
        onClicked: root.save()
    }

    IconButton {
        id: cancel

        anchors.right: parent.right
        anchors.verticalCenter: field.verticalCenter
        visible: root.editing
        icon: "close"
        iconSize: "normal"
        label: TranslationService.tr("network.wifi.cancel")
        onClicked: root.editing = false
    }
}
