#version 440

// Redraws an icon in one colour, `ink`, keeping its shape and some of its shading: a pixel is
// solid where its brightness is close to the ink's and fades towards `fade` where it differs.
// Black ink therefore keeps the dark parts of a colour icon strong and the light parts faint,
// and light ink the reverse, so a full-colour icon and a white symbolic one both stay legible.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ink;           // the colour to draw in; opaque, its alpha is ignored
    float fade;         // the opacity left where the brightness differs most, 0..1
} ubuf;

layout(binding = 1) uniform sampler2D source;   // the icon (premultiplied)

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

void main() {
    vec4 texel = texture(source, qt_TexCoord0);
    vec3 straight = texel.a > 0.0 ? texel.rgb / texel.a : vec3(0.0);
    float gap = abs(dot(straight, LUMA) - dot(ubuf.ink.rgb, LUMA));
    float alpha = texel.a * mix(1.0, ubuf.fade, gap) * ubuf.qt_Opacity;
    fragColor = vec4(ubuf.ink.rgb * alpha, alpha);
}
