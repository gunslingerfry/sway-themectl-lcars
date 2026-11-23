#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;         // seconds, wrapped by the caller at TIME_WRAP * period
    float depth;        // peak luminance change either way
    float period;       // seconds per noise cell in time at tempo 1, about one swing
    float strain;       // 0..1 effort: the surround dims by DIM * strain, the swing peaks grow by GLOW * strain
    vec2 resolution;    // output size in px
} ubuf;

layout(binding = 1) uniform sampler2D source;   // the cached frame texture (premultiplied)

const float CELL_PX = 600.0;      // size of a noise cell on screen
const float TIME_CELLS = 256.0;   // a lamp's hash sequence repeats after this many cells in time
const float RATE_STEPS = 8.0;     // lamp tempos are multiples of 1 / RATE_STEPS
const float RATE_MIN = 0.5;       // slowest lamp, relative to `period`
const float RATE_MAX = 1.5;       // fastest lamp
// Every tempo n / RATE_STEPS completes exactly n hash periods by here, so wrapping z is seamless.
const float TIME_WRAP = TIME_CELLS * RATE_STEPS;
const float CONTRAST = 3.0;       // value noise clusters near 0.5; this spreads it toward +-1
const float DIM = 0.45;           // how far the base colour drops at full strain
const float GLOW = 0.6;           // extra peak gain at full strain, over the dimmed base

float hash(vec3 p) {
    p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// A lattice corner's own tempo, fixed per corner.
float rate(vec2 corner) {
    float r = mix(RATE_MIN, RATE_MAX, hash(vec3(corner, -1.5)));
    return floor(r * RATE_STEPS + 0.5) / RATE_STEPS;
}

// A lattice corner's brightness over time: 1D value noise along z at the corner's tempo.
float lamp(vec2 corner, float z, float cells) {
    float zc = z * rate(corner);
    float k = floor(zc);
    float f = fract(zc);
    f = f * f * (3.0 - 2.0 * f);
    return mix(hash(vec3(corner, mod(k, cells))), hash(vec3(corner, mod(k + 1.0, cells))), f);
}

// Bilinear blend of the four surrounding lamps: value noise in [0, 1], periodic in z every TIME_WRAP.
float noise(vec2 p, float z, float cells) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(lamp(i, z, cells), lamp(i + vec2(1.0, 0.0), z, cells), f.x),
               mix(lamp(i + vec2(0.0, 1.0), z, cells), lamp(i + vec2(1.0, 1.0), z, cells), f.x), f.y);
}

// Two octaves: broad cells give each frame piece its own brightness and tempo, the finer and
// faster one adds a little shimmer inside a piece.
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    vec2 p = qt_TexCoord0 * ubuf.resolution / CELL_PX;
    float z = ubuf.time / ubuf.period;
    float n = (noise(p, z, TIME_CELLS) + 0.5 * noise(p * 2.4 + 11.0, z * 2.0, 2.0 * TIME_CELLS)) / 1.5;
    float swing = clamp(CONTRAST * (n - 0.5), -1.0, 1.0);
    float base = 1.0 - DIM * ubuf.strain;
    // Troughs scale with the dimmed base; peaks rise from it by the depth plus the strain glow.
    float gain = base * (1.0 + ubuf.depth * min(swing, 0.0)) + (ubuf.depth + GLOW * ubuf.strain) * max(swing, 0.0);
    fragColor = vec4(min(c.rgb * gain, c.a), c.a) * ubuf.qt_Opacity;
}
