import QtQuick
import qs.services.theme

// Follows a moving target with a soft spring (P5-001): the pointer, a value
// that changes often. A SpringAnimation cannot be made instant, so the
// Behavior using it is enabled only while things may move:
//
//   Behavior on x { enabled: ThemeService.moving; SpringFollow {} }
SpringAnimation {
    spring: ThemeService.spring
    damping: ThemeService.damping
    epsilon: 0.25
}
