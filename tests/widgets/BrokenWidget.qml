import QtQuick

// Deliberately broken test widget (P2-004): references a type that does not
// exist, so it fails to compile. The bar must log it and keep working.
Item {
    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    // Intentionally unresolved, so this fixture fails at runtime.
    // qmllint disable import
    ThisTypeDoesNotExist {}
}
