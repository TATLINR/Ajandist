#version 440
// Rebuild after editing: bin/shaders
// A page bending through 3D space as it turns over its hinge. The sheet is
// a circular arc whose curvature grows mid-turn; the lower corner leads, as
// it does when a page is lifted by hand. Projection is a simple pinhole, and
// w carries depth so the texture stays perspective-correct.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 coord;
layout(location = 1) out float facing;
layout(location = 2) out float shade;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;   // 0 lying flat, 1 turned over
    float mirror;     // 0 hinge on the left edge, 1 on the right
    float pageW;
    float pageH;
    float eyeX;
    float eyeY;
    float depth;      // camera distance in pixels
    float hasBack;
    float fade;
    float topLead;    // 1: the upper corner leads (turning back)
    vec4 backColor;
};

const float PI = 3.14159265;

void main() {
    // The mesh is laid out transposed: its rows run away from the hinge, so
    // parts of the page further from the hinge are drawn later. Those are
    // the parts that curl up over the rest, which gives correct overlap
    // without a depth buffer.
    float along = qt_MultiTexCoord0.y;   // 0 at the hinge, 1 at the free edge
    float v = qt_MultiTexCoord0.x;       // 0 top, 1 bottom
    coord = vec2(mirror > 0.5 ? 1.0 - along : along, v);
    float s = along * pageW;
    float py = v * pageH;
    float t = clamp(progress, 0.0, 1.0);
    float lift = sin(PI * t);
    // The bound edge turns as one straight line; only the free edge bends,
    // its leading corner ahead of the rest.
    float c = 0.95 * lift;
    float corner = 0.7 + 0.6 * mix(1.0 - v, v, topLead);
    float hinge = max(0.0, PI * t - c);
    float edge = min(PI, PI * t + c * corner);
    float b = edge - hinge;

    float x;
    float z;
    float phi = hinge + b * s / pageW;
    if (b < 0.001) {
        x = s * cos(hinge);
        z = s * sin(hinge);
    } else {
        float r = pageW / b;
        x = r * (sin(phi) - sin(hinge));
        z = r * (cos(hinge) - cos(phi));
    }
    if (mirror > 0.5)
        x = pageW - x;

    facing = phi;
    // Light from slightly in front of the hinge side; flat paper keeps 1.0.
    float lit = abs(cos(phi - 0.35)) / cos(0.35);
    shade = clamp(0.55 + 0.45 * lit, 0.0, 1.0);

    float w = (depth - z) / depth;
    vec2 eye = vec2(eyeX, eyeY);
    vec2 p = eye + (vec2(x, py) - eye) / w;
    gl_Position = qt_Matrix * vec4(p, 0.0, 1.0) * w;
}
