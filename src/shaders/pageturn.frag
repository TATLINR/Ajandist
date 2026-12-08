#version 440
// Rebuild after editing: bin/shaders
layout(location = 0) in vec2 coord;
layout(location = 1) in float facing;
layout(location = 2) in float shade;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float mirror;
    float pageW;
    float pageH;
    float eyeX;
    float eyeY;
    float depth;
    float hasBack;
    float fade;
    float topLead;    // 1: the upper corner leads (turning back)
    vec4 backColor;
};
layout(binding = 1) uniform sampler2D front;
layout(binding = 2) uniform sampler2D back;

void main() {
    vec4 color;
    // facing carries the bend angle, so every pixel of one column of the
    // page agrees on which side is up, even where the page stands edge-on.
    if (cos(facing) >= 0.0) {
        color = texture(front, coord);
    } else if (hasBack > 0.5) {
        color = texture(back, vec2(1.0 - coord.x, coord.y));
    } else {
        // Plain paper, with the ink of the other side faintly showing through.
        vec4 ink = texture(front, coord);
        color = vec4(mix(backColor.rgb, ink.rgb, 0.07) * ink.a, ink.a);
    }
    fragColor = vec4(color.rgb * shade, color.a) * qt_Opacity * fade;
}
