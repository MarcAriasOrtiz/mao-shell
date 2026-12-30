// The assistant's mascot (P6-002), first of two passes: what each part of a
// terminal character shows, four samples a side for each one. terminal.frag
// writes the characters from it. The figures: the character's face (calm,
// speaking or asleep, from assets/assistant/), a sound wave (listening), a
// flight over the net (thinking) and a note (music). One turns into the next
// character by character.
// Output: R light, G kind (0 main colour, 0.5 white, 1 accent), B falling code.
// Only float arithmetic (GLSL ES 100 builds on OpenGL ES drivers).
// Compiled with `qsb --qt6 -o mascot.frag.qsb mascot.frag` (scripts/check.sh
// checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // Seconds.
    float time;
    // Columns and rows of characters.
    vec2 grid;
    // Figures, before and now: 0 calm, 1 listening, 2 thinking, 3 speaking,
    // 4 music, 5 asleep; and how far the change is, 0 to 1.
    float before;
    float now;
    float change;
    // Part of the height, from the top, that the figure takes.
    float part;
    // Width of a character over its height.
    float aspect;
    // Where the pointer is, -1 to 1.
    float look;
};

layout(binding = 1) uniform sampler2D calm;
layout(binding = 2) uniform sampler2D asleep;
layout(binding = 3) uniform sampler2D speaking;
layout(binding = 4) uniform sampler2D open;

float hash(float n) {
    return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

mat2 turn(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, -s, s, c);
}

// Light, kind and whether the figure covers what is behind.
vec3 face(vec2 u, float talk, float sleep) {
    float beat = abs(sin(time * 8.0) * sin(time * 3.1 + 1.0));
    float yaw = 0.62 * sin(time * 0.7) * (1.0 - sleep) + look * 0.8;
    vec2 p = vec2(u.x / 1.12 * 0.5 + 0.5, 0.5 - u.y * 0.5);
    p.y -= 0.009 * sin(time * 2.0) * (1.0 - 0.5 * sleep) + 0.012 * talk * abs(sin(time * 6.0)) + sleep * 0.02;
    p.x -= yaw * 0.035;
    p = (p - 0.5) / 0.95 + 0.5;
    p.y -= 0.012;
    if (p.x < 0.002 || p.x > 0.998 || p.y < 0.002 || p.y > 0.998)
        return vec3(0.0);
    float shut = max(step(0.5, sleep), step(fract(time * 0.23), 0.035));
    vec4 f = shut > 0.5 ? texture(asleep, p) : talk < 0.5 ? texture(calm, p) : beat > 0.35 ? texture(open, p) : texture(speaking, p);
    if (f.a < 0.5)
        return vec3(0.0);
    if (f.g - f.r > 0.4)
        return vec3(1.0, 1.0, 1.0);
    float red = max(0.0, f.r - f.g);
    float white = min(f.r, f.g);
    return vec3((0.7 * red + 0.9 * white) * (1.0 - 0.45 * sleep), red > white ? 0.0 : 0.5, 1.0);
}

vec2 wave(vec2 u) {
    float x = u.x * 1.05;
    float a = 0.0;
    for (int i = 1; i < 6; i++) {
        float f = float(i);
        a += sin(x * (4.0 + f * 3.1) + time * (3.0 + f * 1.7) + f) * sin(time * (1.1 + f * 0.63) + f * 2.0) / f;
    }
    a = abs(a) * 0.62 * exp(-x * x * 1.7) + 0.03;
    float y = abs(u.y);
    float light = y < a ? 0.35 + 0.65 * y / a : 0.0;
    float ring = abs(length(u) - (0.96 + 0.02 * sin(time * 5.0)));
    light = max(light, 0.55 * (1.0 - smoothstep(0.0, 0.03, ring)) * step(0.35, fract(atan(u.y, u.x) * 4.8 + time * 0.15)));
    return vec2(light, step(a * 0.82, y) * step(y, a) * step(0.08, a));
}

vec2 net(vec2 u) {
    float light = 0.0;
    float accent = 0.0;
    vec2 c = u - vec2(0.12 * sin(time * 0.5), 0.08 * cos(time * 0.6));
    for (int i = 0; i < 18; i++) {
        float f = float(i);
        float z = mod(f * 0.62 - time * 2.4, 11.0) + 0.25;
        float n = floor((time * 2.4 + z - f * 0.62) / 11.0 + 0.5) * 18.0 + f;
        for (int s = 0; s < 2; s++) {
            float side = float(s) * 2.0 - 1.0;
            float x = (1.0 + hash(n + side * 7.0) * 1.7) * side / z;
            float w = (0.16 + 0.26 * hash(n * 3.0 + side)) / z;
            float h = (0.35 + 1.5 * hash(n * 5.0 + side * 3.0)) / z;
            vec2 q = c - vec2(x, -0.95 / z + h * 0.5);
            vec2 d = abs(q) - vec2(w, h * 0.5);
            float inside = max(d.x, d.y);
            if (inside < 0.0) {
                float window = step(0.55, hash2(floor(q * z * vec2(9.0, 6.0)) + n));
                float v = (0.22 + 0.7 * smoothstep(-0.05 / z - 0.02, 0.0, inside) + 0.35 * window) * exp(-z * 0.26);
                if (v > light) {
                    light = v;
                    accent = window * step(0.86, hash(n));
                }
            }
        }
    }
    float z = 0.95 / (abs(c.y) + 0.0001);
    float lines = max(step(0.86, fract(c.x * z * 1.4)), step(0.8, fract(z * 1.1 + time * 2.6)));
    light = max(light, 0.75 * lines * step(z, 11.0) * exp(-z * 0.33) * step(c.y, 0.0));
    float r = length(c);
    light = max(light, 0.95 * (1.0 - smoothstep(0.0, 0.05, abs(r - 0.13 - 0.03 * sin(time * 4.0)))) + 0.5 * (1.0 - smoothstep(0.0, 0.11, r)));
    return vec2(light, r < 0.17 ? 1.0 : accent);
}

float box(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return max(d.x, d.y);
}

vec2 note(vec2 u) {
    vec2 p = u;
    p.x /= 0.35 + 0.65 * abs(cos(time * 0.9));
    p.y -= 0.12 + 0.03 * sin(time * 4.0);
    vec2 a = turn(-0.4) * (p - vec2(-0.42, -0.42));
    vec2 b = turn(-0.4) * (p - vec2(0.38, -0.28));
    float d = min(length(a / vec2(1.3, 0.9)) - 0.19, length(b / vec2(1.3, 0.9)) - 0.19);
    d = min(d, box(p - vec2(-0.21, 0.08), vec2(0.045, 0.5)));
    d = min(d, box(p - vec2(0.59, 0.2), vec2(0.045, 0.5)));
    vec2 q = p - vec2(0.19, 0.62);
    q.y -= q.x * 0.16;
    d = min(d, box(q, vec2(0.445, 0.1)));
    if (d < 0.0)
        return vec2(0.72 + 0.28 * sin(p.y * 5.0 + time * 5.0), 0.0);
    float k = (u.x + 1.3) * 9.0;
    float bar = (0.12 + 0.3 * abs(sin(floor(k) * 1.7 + time * 3.0) * sin(floor(k) * 0.6 + time * 1.9))) * step(abs(u.x), 1.2);
    float y = u.y + 1.02;
    if (y > 0.0 && y < bar && fract(k) > 0.22)
        return vec2(0.4 + 0.5 * y / bar, step(bar - 0.07, y));
    return vec2(0.0);
}

vec3 figure(float k, vec2 u) {
    if (k < 0.5)
        return face(u, 0.0, 0.0);
    if (k < 1.5)
        return vec3(wave(u), 0.0);
    if (k < 2.5)
        return vec3(net(u), 0.0);
    if (k < 3.5)
        return face(u, 1.0, 0.0);
    if (k < 4.5)
        return vec3(note(u), 0.0);
    return face(u, 0.0, 1.0);
}

void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    vec2 cell = floor(uv * grid);

    // Rows that slip while it changes, and now and then on their own.
    float glitch = sin(change * 3.14159);
    float row = floor(cell.y / 2.0);
    float slip = (hash(row + floor(time * 14.0)) - 0.5) * glitch * 0.5 * step(0.45, hash(row * 3.0 + floor(time * 9.0)));
    slip += 0.12 * step(0.985, hash(row * 1.7 + floor(time * 6.0))) * step(0.8, hash(floor(time * 1.3)));

    vec2 u = vec2((uv.x * 2.0 - 1.0) * grid.x * aspect / (grid.y * part) + slip, (uv.y - 1.0 + part * 0.5) * 2.0 / part);
    float threshold = hash2(cell * 1.3 + 7.0) * 0.75 + 0.25 * (1.0 - uv.y);
    vec3 a = threshold <= change ? figure(now, u) : figure(before, u);
    float edge = change > 0.0 && change < 1.0 ? 1.0 - smoothstep(0.0, 0.16, abs(threshold - change)) : 0.0;
    a.x = max(a.x * (1.0 - 0.3 * glitch), edge * hash2(cell + floor(time * 20.0)));

    float column = hash(cell.x * 1.91);
    float fall = fract(uv.y * 0.75 + time * (0.25 + 0.6 * column) * 0.42 + column * 7.0);
    float some = step(0.35, hash(cell.x * 5.3));
    float code = max(pow(fall, 9.0) * 0.62, step(0.985, fall) * 0.8) * some;
    fragColor = vec4(a.x, max(a.y, 0.0), code * (1.0 - a.z), 1.0);
}
