// Content reveal (P5-004): a panel's content appears in order, from the side
// of the bar it opens from toward the far side, as a soft edge that sweeps
// across it. Compiled with `qsb --qt6 -o reveal.frag.qsb reveal.frag`
// (scripts/check.sh checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // 0 (nothing shown) to 1 (everything shown).
    float progress;
    // Unit vector from the bar side toward the far side, in item coordinates
    // (0..1); for example (0, 1) for a panel of the top bar.
    vec2 direction;
    // Width of the soft edge, as a fraction of the item.
    float softness;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    // Position along the direction, 0 at the bar side and 1 at the far side.
    float t = dot(qt_TexCoord0, direction) + (direction.x < 0.0 ? 1.0 : 0.0) * -direction.x
            + (direction.y < 0.0 ? 1.0 : 0.0) * -direction.y;
    float edge = progress * (1.0 + softness);
    float shown = 1.0 - smoothstep(edge - softness, edge, t);
    fragColor = texture(source, qt_TexCoord0) * shown * qt_Opacity;
}
