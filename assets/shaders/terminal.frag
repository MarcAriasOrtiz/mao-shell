// The assistant's mascot (P6-002), second pass: writes the figure of
// mascot.frag with terminal characters, denser where there is more light, over
// a faint copy of the figure so its shape stays sharp.
// Compiled with `qsb --qt6 -o terminal.frag.qsb terminal.frag` (scripts/check.sh
// checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 grid;
    // Item size and corner radius, in px.
    vec2 size;
    float radius;
    vec4 back;
    vec4 main_;
    vec4 light;
    vec4 accent;
};

// mascot.frag's picture, and 8 rows of 8 characters from faint to dense.
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D glyphs;

float hash2(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec4 at(vec2 p) {
    return texture(source, p / grid);
}

void main() {
    vec2 p = qt_TexCoord0 * grid;
    vec2 c = floor(p);
    vec2 f = p - c;
    vec4 fine = at(p);
    float average = 0.25 * (at(c + 0.25).r + at(c + vec2(0.75, 0.25)).r + at(c + vec2(0.25, 0.75)).r + at(c + 0.75).r);
    vec4 s = at(c + 0.5);
    float figure = max(average, s.r * 0.8);
    float bright = max(figure, s.b * (1.0 - 0.55 * step(0.12, figure)));
    bool code = figure < 0.1;

    float often = 1.5 + 9.0 * step(0.9, hash2(c + 3.0));
    float turn = floor(time * often + hash2(c) * 20.0);
    float which = floor(hash2(c + turn * 0.37) * 8.0);
    float level = code && s.b > 0.05 ? 5.0 + floor(hash2(c + 1.0) * 3.0) : clamp(floor(pow(bright, 0.75) * 8.0), 0.0, 7.0);
    float ink = texture(glyphs, (vec2(which, level) + f) / 8.0).a;

    float lit = code ? bright : fine.r;
    vec3 colour = mix(main_.rgb * 0.3, main_.rgb * 1.1, smoothstep(0.06, 0.55, lit));
    colour = mix(colour, light.rgb, smoothstep(0.75, 1.0, lit));
    if (fine.g > 0.8)
        colour = accent.rgb * 1.2;
    else if (fine.g > 0.25)
        colour = mix(light.rgb * 0.34, light.rgb, smoothstep(0.15, 0.8, lit));
    if (code)
        colour = mix(main_.rgb * 0.42, light.rgb, step(0.75, s.b)) * (0.4 + s.b);

    float glow = 0.0;
    for (int i = -1; i < 2; i++) {
        for (int j = -1; j < 2; j++) {
            vec4 z = at(c + 0.5 + vec2(float(i), float(j)) * 1.4);
            glow += z.r * 0.05 + step(0.8, z.g) * 0.13;
        }
    }

    vec3 o = back.rgb + colour * ink * smoothstep(0.02, 0.12, bright) * (code ? 0.8 + 0.5 * bright : 0.15 + 1.2 * smoothstep(0.0, 0.5, lit));
    if (figure >= 0.03)
        o += 0.6 * colour * lit;
    o += (fine.g > 0.8 ? accent.rgb : main_.rgb) * glow * 0.2;
    o *= 0.93 + 0.07 * sin(qt_TexCoord0.y * size.y * 3.14159 * 0.66);
    vec2 w = qt_TexCoord0 - 0.5;
    o *= 1.0 - dot(w, w) * 0.55;
    vec2 q = abs(w) * size - size * 0.5 + radius;
    float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
    fragColor = vec4(clamp(o, 0.0, 1.0), 1.0) * qt_Opacity * clamp(0.5 - edge, 0.0, 1.0);
}
