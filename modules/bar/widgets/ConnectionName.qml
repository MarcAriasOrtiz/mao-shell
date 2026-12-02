import QtQuick
import qs.components.buttons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.network
import qs.services.panels
import qs.services.theme

// A connection's name with a pencil to give it another one (an alias of
// mao-shell; the connection itself is not changed).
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
        anchors.left: parent.left
        anchors.right: pencil.left
        anchors.rightMargin: ThemeService.spacingSm
        height: Math.max(first.height, pencil.height)

        TextLabel {
            id: first

            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.6)
            text: root.nameFirst ? root.shown : root.label
            tone: root.nameFirst ? "normal" : "muted"
        }

        TextLabel {
            anchors.left: first.right
            anchors.leftMargin: ThemeService.spacing
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideMiddle
            text: root.nameFirst ? root.label : root.shown
            tone: root.nameFirst ? "muted" : "normal"
        }
    }

    IconButton {
        id: pencil

        anchors.right: parent.right
        anchors.verticalCenter: texts.verticalCenter
        visible: !root.editing
        icon: "edit"
        iconSize: "sm"
        label: TranslationService.tr("network.rename")
        onClicked: root.edit()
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
