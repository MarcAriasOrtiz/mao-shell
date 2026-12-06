// Bar lens (P5-002): every icon and character of a bar near the pointer is
// lifted toward the desktop and slightly magnified, more the closer it is,
// following the frame's hover swelling. Compiled with
// `qsb --qt6 -o barlens.frag.qsb barlens.frag` (scripts/check.sh checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // Pointer centre along the bar, in px of the item.
    float along;
    // Half the width of the effect, in px.
    float halfWidth;
    // Largest shift toward the desktop, in px.
    float lift;
    // Largest extra scale (0.2 = 20 % larger).
    float zoom;
    // 1 on the left and right bars.
    float vertical;
    // +1 when the desktop is toward larger coordinates across the bar, else -1.
    float inward;
    // Item size in px.
    vec2 size;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 px = qt_TexCoord0 * size;
    bool v = vertical > 0.5;
    float t = v ? px.y : px.x;
    float c = v ? px.x : px.y;
    float crossMid = (v ? size.x : size.y) * 0.5;
    float d = abs(t - along);
    float w = d < halfWidth ? 0.5 * (1.0 + cos(3.14159265 * d / halfWidth)) : 0.0;
    float s = 1.0 + zoom * w;
    float srcT = along + (t - along) / s;
    float srcC = crossMid + (c - crossMid - inward * lift * w) / s;
    vec2 uv = (v ? vec2(srcC, srcT) : vec2(srcT, srcC)) / size;
    vec4 color = (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) ? vec4(0.0) : texture(source, uv);
    fragColor = color * qt_Opacity;
}
