// Sound wave in a General Dashboard tile (P5-024): from cava's 24 values
// (VisualizerService), a smooth line rising from the tile's bottom, the
// lowest frequencies in the middle, mirrored left and right; a fill fading
// toward the top under it. Same data as the bottom bar's wave and the ring.
// Only float arithmetic (GLSL ES 100 builds on OpenGL ES drivers).
// Compiled with `qsb --qt6 -o tilewave.frag.qsb tilewave.frag` (scripts/check.sh
// checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // Item size in px.
    vec2 size;
    // Height of the quiet line and the most the sound adds, in px.
    float base;
    float amp;
    // Premultiplied colour of the line; the fill uses it fainter.
    vec4 color;
    vec4 v0;
    vec4 v1;
    vec4 v2;
    vec4 v3;
    vec4 v4;
    vec4 v5;
};

float pick(vec4 q, float j) {
    return j < 0.5 ? q.x : j < 1.5 ? q.y : j < 2.5 ? q.z : q.w;
}

float value(float i) {
    float k = clamp(i, 0.0, 23.0);
    vec4 q = k < 4.0 ? v0 : k < 8.0 ? v1 : k < 12.0 ? v2 : k < 16.0 ? v3 : k < 20.0 ? v4 : v5;
    return pick(q, k - floor(k / 4.0) * 4.0);
}

// Catmull-Rom over the values at u (0..1), never below 0.
float sampleAt(float u) {
    float f = clamp(u, 0.0, 1.0) * 23.0;
    float i = min(floor(f), 22.0);
    float t = f - i;
    float p0 = value(i - 1.0), p1 = value(i), p2 = value(i + 1.0), p3 = value(i + 2.0);
    float v = 0.5 * (2.0 * p1 + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t);
    return clamp(v, 0.0, 1.0);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    // Height above the bottom, and 0 in the middle, 1 at both sides.
    float y = size.y - p.y;
    float u = abs(qt_TexCoord0.x * 2.0 - 1.0);
    float edge = base + amp * sampleAt(u);
    float line = clamp(1.25 - abs(y - edge), 0.0, 1.0);
    float fill = y < edge ? 0.45 * (1.0 - y / max(edge, 0.001)) + 0.15 : 0.0;
    fragColor = color * max(line, fill) * qt_Opacity;
}
