// Audio wave of the bottom bar (P5-011): the border rises with the music in
// up to two regions beside the media widget, the lowest frequencies next to
// it, faded to nothing at both ends of each region. Drawn on the GPU from
// cava's 24 values, so the frame is not rebuilt for every frame of sound.
// Compiled with `qsb --qt6 -o wave.frag.qsb wave.frag` (scripts/check.sh
// checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // Item size in px; the border is its bottom edge.
    vec2 size;
    // Regions in px of the item: (a, b, toward the player at b: 1, else 0,
    // on: 1 or 0).
    vec4 first;
    vec4 second;
    // Largest rise in px.
    float rise;
    // Premultiplied fill colour.
    vec4 color;
    // The 24 values 0..1, four per vector.
    vec4 v0;
    vec4 v1;
    vec4 v2;
    vec4 v3;
    vec4 v4;
    vec4 v5;
};

float value(int i) {
    int k = clamp(i, 0, 23);
    vec4 q = k < 4 ? v0 : k < 8 ? v1 : k < 12 ? v2 : k < 16 ? v3 : k < 20 ? v4 : v5;
    int j = k - (k / 4) * 4;
    return j == 0 ? q.x : j == 1 ? q.y : j == 2 ? q.z : q.w;
}

// Catmull-Rom over the values at u (0..1), never below 0.
float sampleAt(float u) {
    float f = clamp(u, 0.0, 1.0) * 23.0;
    int i = int(min(floor(f), 22.0));
    float t = f - float(i);
    float p0 = value(i - 1), p1 = value(i), p2 = value(i + 1), p3 = value(i + 2);
    float v = 0.5 * (2.0 * p1 + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t);
    return max(v, 0.0);
}

float liftIn(vec4 r, float x) {
    if (r.w < 0.5 || x < r.x || x > r.y || r.y <= r.x)
        return 0.0;
    float t = (x - r.x) / (r.y - r.x);
    float u = r.z > 0.5 ? 1.0 - t : t;
    return rise * sampleAt(u) * sin(3.14159265 * t);
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    float lift = max(liftIn(first, px.x), liftIn(second, px.x));
    float fromBottom = size.y - px.y;
    // One pixel of soft edge.
    float cover = clamp(lift - fromBottom + 0.5, 0.0, 1.0);
    fragColor = color * cover * qt_Opacity;
}
