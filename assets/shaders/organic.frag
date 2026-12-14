// Organic card shape of the General Dashboard's tiles (P5-024 step 8): a
// rounded rectangle whose edges bend softly and irregularly, filled with one
// colour. The bends come from a smooth field of sines that `phase` moves
// slowly; every time factor is a whole number, so phase can run from 0 to
// 2*pi and start again without a jump. `seed` makes each tile's shape its
// own. The shape stays `amplitude` px inside the item, so it is never cut.
// Only float arithmetic: the GLSL ES 100 build (OpenGL ES drivers, such as
// NVIDIA's here) rejects integer clamp and mixed int/float expressions.
// Compiled with `qsb --qt6 -o organic.frag.qsb organic.frag` (scripts/check.sh
// checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // Item size in px.
    vec2 size;
    // Corner radius and how far the edges bend, in px.
    float radius;
    float amplitude;
    // 0..2*pi, moved slowly while the shape is shown (fixed otherwise).
    float phase;
    float seed;
    // Fill colour, premultiplied.
    vec4 color;
};

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 halfSize = size * 0.5;
    float inset = amplitude;
    float r = min(radius, min(halfSize.x, halfSize.y) - inset);
    vec2 q = abs(p - halfSize) - (halfSize - vec2(inset + r));
    float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;

    // Wavelengths of a few hundred px: soft bends, never ripples.
    float f = 6.2831853 / 260.0;
    float s = seed * 6.2831853;
    float n = 0.55 * sin(p.x * f + phase + s) * cos(p.y * f * 1.3 - phase + 2.0 * s)
        + 0.30 * sin((p.x + p.y) * f * 0.7 + 2.0 * phase + 3.0 * s)
        + 0.15 * cos((p.x - p.y) * f * 1.9 - phase + 5.0 * s);
    d += amplitude * n;

    float alpha = clamp(0.5 - d, 0.0, 1.0);
    fragColor = color * alpha * qt_Opacity;
}
