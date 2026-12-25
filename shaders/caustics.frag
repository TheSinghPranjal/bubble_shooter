#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Light through rippling water, laid over background art, plus a soft vignette.
// Premultiplied output: rgb adds light, alpha removes it, so one draw does both.
uniform vec2 uSize;
uniform float uTime;
uniform float uStrength;
out vec4 fragColor;

float caustic(vec2 uv, float t) {
  vec2 p = mod(uv * 6.2831853, 6.2831853) - 250.0;
  vec2 i = p;
  float c = 1.0;
  for (int n = 0; n < 4; n++) {
    float k = t * (1.0 - 3.5 / float(n + 1));
    i = p + vec2(cos(k - i.x) + sin(k + i.y), sin(k - i.y) + cos(k + i.x));
    c += 1.0 / length(vec2(p.x / (sin(i.x + k) * 200.0), p.y / (cos(i.y + k) * 200.0)));
  }
  c = 1.17 - pow(c / 4.0, 1.4);
  return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  float aspect = uSize.x / uSize.y;
  // The pattern lies on a floor that recedes towards the middle of the screen.
  float depth = max(uv.y - 0.38, 0.0);
  vec2 ground = vec2((uv.x - 0.5) * aspect / (0.25 + depth), 0.45 / (0.25 + depth)) * 0.9;
  float floorLight = caustic(ground, uTime * 0.55 + 23.0) * smoothstep(0.08, 0.5, depth);
  // Faint shafts from the lamp, upper left.
  float across = uv.x * aspect + uv.y * 0.55;
  float shafts = (0.5 + 0.5 * sin(across * 17.0 + uTime * 0.25)) * (0.5 + 0.5 * sin(across * 7.0 - uTime * 0.17));
  shafts *= smoothstep(0.85, 0.0, uv.y) * 0.16;
  vec3 light = (vec3(0.80, 0.95, 1.0) * floorLight * 0.55 + vec3(1.0, 0.95, 0.82) * shafts) * uStrength;
  vec2 q = uv - 0.5;
  float shade = smoothstep(0.35, 1.0, dot(q, q) * 1.9) * 0.22 * min(1.0, uStrength * 1.7);
  fragColor = vec4(light * (1.0 - shade), shade);
}
