// Audio visualizer of the bottom bar (P5-011), in up to two regions beside
// the media widget. Drawn on the GPU, so the frame's shape is not rebuilt
// for every frame of sound. Three styles:
//   wave: a smooth curve through cava's 24 values rising from the border,
//     filled in the bar's colour, the lowest frequencies next to the player
//     (mirrored on both sides of it), with short ramps at the region's ends.
//   ripple: the bar's top border is the sound line: it goes up and down (the
//     bar shrinks below its border, into the dip BarFrame cut in the hole)
//     and the waves travel away from the player: next to it the loudness of
//     now, at the far end the loudness of about a second ago.
//   bars: rounded bars standing on the border from cava's 24 values, the
//     lowest frequencies next to the player.
// Only float arithmetic: the GLSL ES 100 build (OpenGL ES drivers, such as
// NVIDIA's here) rejects integer clamp and mixed int/float expressions.
// Compiled with `qsb --qt6 -o wave.frag.qsb wave.frag` (scripts/check.sh
// checks it).
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // Item size in px: from `rise` above the border to `dip` below it.
    vec2 size;
    // Regions in px of the item: (a, b, toward the player at b: 1, else 0,
    // phase of the crests 0..1); off when b <= a.
    vec4 first;
    vec4 second;
    // Largest rise above the border and largest fall below it, in px.
    float rise;
    float dip;
    // Premultiplied fill colour (the frame's) and the colour the fill turns
    // into toward the top (the palette's accent), by `gradient` 0..1.
    vec4 color;
    vec4 accent;
    float gradient;
    // The 24 spectrum values 0..1, four per vector.
    vec4 v0;
    vec4 v1;
    vec4 v2;
    vec4 v3;
    vec4 v4;
    vec4 v5;
    // The 32 loudness values 0..1, newest first, four per vector.
    vec4 h0;
    vec4 h1;
    vec4 h2;
    vec4 h3;
    vec4 h4;
    vec4 h5;
    vec4 h6;
    vec4 h7;
    // Time since the newest loudness value, in frames (0..1).
    float shift;
    // 0: wave, 1: bars, 2: ripple.
    float style;
    // Bars: width and gap in px. Wave: length of one crest and trough.
    float barWidth;
    float barGap;
    float wavelength;
    // A new wallpaper's colours (P5-012): the frame sweeps them in from both
    // ends of the bottom bar toward the middle (BarFrame's reveal); the wave
    // keeps the old colours (premultiplied, like color and accent) where the
    // sweep has not arrived yet. `wipe` 0..1 is the sweep's progress (1: all
    // new), `originX` the item's x in the window and `screenWidth` the
    // window's width, in px.
    vec4 oldColor;
    vec4 oldAccent;
    float wipe;
    float originX;
    float screenWidth;
    // The gradient's middle colours (the palette's primary, then secondary,
    // premultiplied), between the frame's at the border and the accent at
    // the top; and the old ones of a new wallpaper's sweep.
    vec4 low;
    vec4 mid;
    vec4 oldLow;
    vec4 oldMid;
};

float pick(vec4 q, float j) {
    return j < 0.5 ? q.x : j < 1.5 ? q.y : j < 2.5 ? q.z : q.w;
}

float value(float i) {
    float k = clamp(i, 0.0, 23.0);
    vec4 q = k < 4.0 ? v0 : k < 8.0 ? v1 : k < 12.0 ? v2 : k < 16.0 ? v3 : k < 20.0 ? v4 : v5;
    return pick(q, k - floor(k / 4.0) * 4.0);
}

float hist(float i) {
    float k = clamp(i, 0.0, 31.0);
    vec4 q = k < 4.0 ? h0 : k < 8.0 ? h1 : k < 12.0 ? h2 : k < 16.0 ? h3 : k < 20.0 ? h4 : k < 24.0 ? h5 : k < 28.0 ? h6 : h7;
    return pick(q, k - floor(k / 4.0) * 4.0);
}

// Catmull-Rom over the spectrum at u (0..1), never below 0.
float sampleAt(float u) {
    float f = clamp(u, 0.0, 1.0) * 23.0;
    float i = min(floor(f), 22.0);
    float t = f - i;
    float p0 = value(i - 1.0), p1 = value(i), p2 = value(i + 1.0), p3 = value(i + 2.0);
    float v = 0.5 * (2.0 * p1 + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t);
    return max(v, 0.0);
}

// Loudness `age` frames ago, smooth between values.
float loudness(float age) {
    float f = clamp(age, 0.0, 31.0);
    float i = min(floor(f), 30.0);
    return mix(hist(i), hist(i + 1.0), smoothstep(0.0, 1.0, f - i));
}

bool inRegion(vec4 r, float x) {
    return r.y > r.x && x > r.x && x < r.y;
}

// The lowered floor (wave and bars): from the border at the region's ends
// down to `dip` below it, smoothly; t is 0..1 along the region.
float floorAt(float t) {
    return -dip * smoothstep(0.0, 0.08, t) * smoothstep(0.0, 0.08, 1.0 - t);
}

// Wave: the curve at x, px above the border (negative below it): from the
// lowered floor up by the spectrum, as high as `rise` above the border.
float curveIn(vec4 r, float x) {
    if (!inRegion(r, x))
        return 0.0;
    float t = (x - r.x) / (r.y - r.x);
    float u = r.z > 0.5 ? 1.0 - t : t;
    float ramp = smoothstep(0.0, 0.08, t) * smoothstep(0.0, 0.08, 1.0 - t);
    return floorAt(t) + (rise + dip) * sampleAt(u) * ramp;
}

// Ripple: how far the line is from the border at x (px, up is positive).
float lineIn(vec4 r, float x) {
    if (!inRegion(r, x))
        return 0.0;
    float len = r.y - r.x;
    float t = (x - r.x) / len;
    float u = r.z > 0.5 ? 1.0 - t : t;
    float amp = loudness(u * 31.0 - shift);
    // Short ramps at both ends; the waves calm a little as they travel.
    float fade = smoothstep(0.0, 0.05, t) * smoothstep(0.0, 0.05, 1.0 - t) * (1.0 - 0.35 * u);
    float wave = sin(6.28318531 * (u * len / max(wavelength, 1.0) - r.w));
    float d = amp * fade * wave;
    return d > 0.0 ? d * rise : d * dip;
}

// Bars: coverage at x, y px above the border; they stand on the lowered
// floor.
float barsIn(vec4 r, float x, float yb) {
    if (!inRegion(r, x))
        return 0.0;
    float base = floorAt((x - r.x) / (r.y - r.x));
    if (yb < base)
        return 1.0;
    float y = yb - base;
    float w = max(barWidth, 1.0);
    float pitch = w + max(barGap, 0.0);
    float len = r.y - r.x;
    float n = max(floor((len + barGap) / pitch), 1.0);
    float lx = x - (r.x + (len - (n * pitch - barGap)) * 0.5);
    if (lx < 0.0 || lx > n * pitch)
        return 0.0;
    float idx = min(floor(lx / pitch), n - 1.0);
    float inx = lx - idx * pitch;
    if (inx > w)
        return 0.0;
    float t = (idx + 0.5) / n;
    float u = r.z > 0.5 ? 1.0 - t : t;
    float h = (rise + dip) * sampleAt(u) * (0.4 + 0.6 * sin(3.14159265 * t));
    if (h < 1.0)
        return 0.0;
    float rr = min(w * 0.5, h * 0.5);
    float dx = inx - w * 0.5;
    float body = y < h - rr ? 1.0 : clamp(rr - length(vec2(dx, y - (h - rr))) + 0.5, 0.0, 1.0);
    float side = clamp(min(inx, w - inx) + 0.5, 0.0, 1.0);
    return body * side;
}

// The fill at `y` px above the border. The bar is lowered beside the player
// (down to `dip` below the border) and the wave rises from there: its lower
// part keeps the frame's colour, like the bar beside it; colour comes in as
// it nears the border (the palette's primary at the border), its secondary
// a third of the rise above and its accent from three quarters of the rise.
// `strength` 0..1 (the region's ends: 0) times `gradient` (0: off) says how
// much of that colour is shown, so it never starts suddenly at an end.
vec4 tint(float y, float strength, vec4 base, vec4 c1, vec4 c2, vec4 c3) {
    float start = -dip * 0.6;
    float m = max(rise * 0.33, 12.0);
    float h = max(rise * 0.75, m + 6.0);
    vec4 g = y < 0.0 ? mix(base, c1, smoothstep(start, 0.0, y))
        : y < m ? mix(c1, c2, smoothstep(0.0, m, y))
        : mix(c2, c3, smoothstep(m, h, y));
    return mix(base, g, gradient * strength);
}

// How much colour the wave takes at x: none at the region's ends (the outer
// end and the player's), all from a quarter of the way in.
float strengthAt(float x) {
    vec4 r = inRegion(first, x) ? first : second;
    if (!inRegion(r, x))
        return 0.0;
    float t = (x - r.x) / (r.y - r.x);
    return smoothstep(0.0, 0.25, t) * smoothstep(0.0, 0.25, 1.0 - t);
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    // Px above the border (negative below it).
    float y = size.y - dip - px.y;
    float cover = 0.0;
    if (style > 1.5) {
        if (inRegion(first, px.x) || inRegion(second, px.x)) {
            float line = inRegion(first, px.x) ? lineIn(first, px.x) : lineIn(second, px.x);
            // One pixel of soft edge.
            cover = clamp(line - y + 0.5, 0.0, 1.0);
        }
    } else if (style > 0.5) {
        cover = max(barsIn(first, px.x, y), barsIn(second, px.x, y));
    } else if (inRegion(first, px.x) || inRegion(second, px.x)) {
        float lift = inRegion(first, px.x) ? curveIn(first, px.x) : curveIn(second, px.x);
        cover = clamp(lift - y + 0.5, 0.0, 1.0);
    }
    float gx = originX + px.x;
    bool old = min(gx, screenWidth - gx) > wipe * screenWidth * 0.5;
    fragColor = tint(y, strengthAt(px.x), old ? oldColor : color, old ? oldLow : low, old ? oldMid : mid, old ? oldAccent : accent)
        * cover * qt_Opacity;
}
