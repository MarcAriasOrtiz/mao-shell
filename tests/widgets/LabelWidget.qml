import QtQuick
import qs.components.text

// Test widget for the bar widget framework (P2-004): shows its id-independent
// text setting, or "dev", and the orientation it was given. Loaded only as the
// development widget (MAO_SHELL_DEV_WIDGET).
TextLabel {
    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    text: vertical ? "D\nE\nV" : "dev widget"
    size: "sm"
}
