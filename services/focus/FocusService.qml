pragma Singleton

import QtQuick
import Quickshell
import "focusLogic.js" as Logic

// Whether keyboard focus is shown, shared by every mao-shell window, like
// `:focus-visible` in a browser: a pointer press hides it, so a control that
// takes the focus on a click does not stay highlighted; the focus moving
// with no press just before (Tab, the arrow keys, a keyboard shortcut that
// opens a surface) shows it again. Text inputs show their focus always.
//
// Each window holds a FocusWatch, which reports presses and focus moves.
Singleton {
    id: root

    // Whether focus indicators are drawn now.
    readonly property bool keyboard: d.keyboard

    // A focus move this soon after a press or release still comes from the
    // pointer (a click that opens a panel focuses its first item).
    readonly property int pointerGraceMs: 400

    // A pointer press or release in a mao-shell window.
    function pointerUsed() {
        d.pointerAt = Date.now();
        d.keyboard = false;
    }

    // The focused item of a mao-shell window changed.
    function focusMoved() {
        d.keyboard = Logic.shownAfterFocusMove(Date.now(), d.pointerAt, root.pointerGraceMs, d.keyboard);
    }

    QtObject {
        id: d

        property bool keyboard: true
        property real pointerAt: 0
    }
}
