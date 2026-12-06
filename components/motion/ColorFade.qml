import QtQuick
import qs.services.theme

// Colour changes (P5-001), timed like fades.
//
//   Behavior on color { ColorFade {} }
ColorAnimation {
    duration: ThemeService.fadeDuration
    easing.type: Easing.OutQuad
}
