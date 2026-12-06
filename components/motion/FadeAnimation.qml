import QtQuick
import qs.services.theme

// Opacity (P5-001): short with reduced motion, instant when animations are
// off.
//
//   Behavior on opacity { FadeAnimation {} }
NumberAnimation {
    duration: ThemeService.fadeDuration
    easing.type: Easing.OutQuad
}
