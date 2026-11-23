#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;         // seconds; drives the horizontal drift
    vec2 resolution;    // output size in px
    float warp;         // 0..1; radial stretch from the screen centre
    float seed;         // per-output variation of the star layout
} ubuf;

const float DENSITY = 0.55;         // share of cells that hold a star
const float RARE = 0.97;            // b.y above this marks a brighter star
const float RARE_GAIN = 1.3;
const vec3 COOL = vec3(0.78, 0.86, 1.0);
const vec3 WARM = vec3(1.0, 0.88, 0.76);
const int TAPS = 4;                 // radial taps per layer while warping

vec3 hash32(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + 33.33);
    return fract((p3.xxy + p3.yzz) * p3.zyx);
}

// Light that the star seeded in grid cell `id` casts on pixel `p`. All positions are screen px.
// `lambda` is the streak length as a fraction of the star's distance from the screen centre.
vec3 glow(vec2 id, vec2 p, vec2 drift, float cell, float peak, float sigma, float lambda, float layer) {
    vec2 key = id + vec2(layer * 131.0 + ubuf.seed * 57.0, layer * 71.0);
    vec3 a = hash32(key);
    vec3 b = hash32(key + 19.19);
    if (b.x > DENSITY) {
        return vec3(0.0);
    }
    float margin = 3.0 * sigma + 1.0;
    vec2 star = id * cell + margin + a.xy * (cell - 2.0 * margin) - drift;
    float lum = peak * (0.35 + 0.65 * a.z * a.z) * (b.y > RARE ? RARE_GAIN : 1.0);

    vec2 center = 0.5 * ubuf.resolution;
    vec2 sv = star - center;
    float rs = max(length(sv), 1.0);
    vec2 u = sv / rs;
    vec2 pv = p - center;
    float dr = dot(pv, u) - rs;                 // along the star's radial line, > 0 outward of the star
    float dp = u.x * pv.y - u.y * pv.x;         // distance from that line
    float tail = lambda * rs;
    float along = dr < 0.0 ? -dr : max(dr - tail, 0.0);
    float falloff = exp(-(along * along + dp * dp) / (2.0 * sigma * sigma));
    float fade = 1.0 - 0.7 * smoothstep(0.0, 1.0, clamp(dr / max(tail, 1.0), 0.0, 1.0));
    float energy = inversesqrt(1.0 + tail / (40.0 * sigma));
    return mix(COOL, WARM, b.z) * lum * falloff * fade * energy;
}

// One parallax layer: cell size and drift speed in px, peak brightness, star radius, warp stretch gain.
vec3 layerGlow(vec2 p, float cell, float speed, float peak, float sigma, float stretch, float index) {
    vec2 drift = vec2(ubuf.time * speed, 0.0);
    if (ubuf.warp < 0.002) {
        return glow(floor((p + drift) / cell), p, drift, cell, peak, sigma, 0.0, index);
    }
    // Stars whose streak reaches p sit on the radial line through p: walk it inward
    // and test the 2x2 cells around each tap. Tap spacing stays under one cell.
    float lambda = ubuf.warp * stretch;
    vec2 pv = p - 0.5 * ubuf.resolution;
    float r = length(pv);
    vec2 u = pv / max(r, 1.0);
    float spacing = lambda * r / (1.0 + lambda) / float(TAPS);
    vec3 col = vec3(0.0);
    for (int i = 0; i <= TAPS; ++i) {
        vec2 q = 0.5 * ubuf.resolution + u * (r - float(i) * spacing);
        vec2 base = floor((q + drift) / cell - 0.5);
        for (int k = 0; k < 4; ++k) {
            vec2 id = base + vec2(float(k - 2 * (k / 2)), float(k / 2));
            col = max(col, glow(id, p, drift, cell, peak, sigma, lambda, index));
        }
    }
    return col;
}

void main() {
    vec2 p = qt_TexCoord0 * ubuf.resolution;
    vec3 col = layerGlow(p, 60.0, 3.0, 0.30, 0.50, 0.08, 0.0)
        + layerGlow(p, 100.0, 6.0, 0.40, 0.65, 0.16, 1.0)
        + layerGlow(p, 170.0, 12.0, 0.50, 0.80, 0.26, 2.0);
    fragColor = vec4(col, 1.0) * ubuf.qt_Opacity;
}
