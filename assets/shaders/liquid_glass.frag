#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uOrigin;
uniform vec2 uBoxSize;
uniform float uRadius;
uniform float uRefraction;
uniform float uSaturation;
uniform sampler2D uTexture;

out vec4 fragColor;

vec3 adjustSaturation(vec3 color, float saturation) {
  const vec3 luma = vec3(0.2126, 0.7152, 0.0722);
  float gray = dot(color, luma);
  return mix(vec3(gray), color, saturation);
}

void main() {
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / safeSize;

  vec2 halfBox = max(uBoxSize * 0.5, vec2(1.0));
  vec2 localP = (frag - uOrigin) - halfBox;
  float r = min(uRadius, min(halfBox.x, halfBox.y));

  // Rounded-rectangle SDF in physical pixels centered on the navbar
  vec2 q = abs(localP) - (halfBox - vec2(r));
  float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;

  // Outward normal at this pixel
  vec2 grad;
  if (q.x > 0.0 && q.y > 0.0) {
    grad = normalize(q) * sign(localP);
  } else if (q.x > q.y) {
    grad = vec2(sign(localP.x), 0.0);
  } else {
    grad = vec2(0.0, sign(localP.y));
  }

  // Smooth liquid glass lens curve from the rim inward
  float bezel = halfBox.y * 0.75;
  float edgeIn = max(-d, 0.0);
  float t = clamp(1.0 - edgeIn / max(bezel, 1.0), 0.0, 1.0);
  float curve = t * t * (2.3 - 1.3 * t);

  // Optical refraction displacement converted to backdrop UV space
  vec2 dispPx = -grad * (curve * uRefraction * halfBox.y);
  vec2 offset = dispPx / safeSize;

  // Subtle chromatic dispersion along the refracted rim
  vec2 uvR = clamp(uv + offset * 1.04, vec2(0.001), vec2(0.999));
  vec2 uvG = clamp(uv + offset,        vec2(0.001), vec2(0.999));
  vec2 uvB = clamp(uv + offset * 0.96, vec2(0.001), vec2(0.999));

  float cr = texture(uTexture, uvR).r;
  float cg = texture(uTexture, uvG).g;
  float cb = texture(uTexture, uvB).b;
  float ca = texture(uTexture, uvG).a;

  vec3 color = adjustSaturation(vec3(cr, cg, cb), uSaturation);

  fragColor = vec4(clamp(color, 0.0, 1.0), ca);
}
