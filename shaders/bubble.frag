#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// One ball: candy gloss for colours, physically based for stone, glass and ice. Runs once per look and size, because BubbleSprites caches the result.
uniform vec2 uCenter;
uniform float uRadius;
uniform float uMaterial; // 0 plain, 1 two colours, 2 rainbow, 3 stone, 4 glass, 5 frozen
uniform vec3 uColorA;
uniform vec3 uColorB;
out vec4 fragColor;

const float PI = 3.14159265;
const vec3 LIGHT = vec3(-0.455, -0.646, 0.613); // y points down, z at the viewer

float hash(vec3 p) {
  p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
  p *= 17.0;
  return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
  vec3 i = floor(x), f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
             mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
  return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.29 + noise(p * 4.3 + 9.1) * 0.16;
}

vec3 linear(vec3 c) { return pow(c, vec3(2.2)); }

// ACES filmic curve (Narkowicz fit).
vec3 aces(vec3 x) { return clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

vec3 rainbow(vec2 p) {
  float h = fract(atan(p.x, -p.y) / (2.0 * PI));
  return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.14, 0.92);
}

// The room the ball mirrors: bright sky, dim floor and one rectangular soft box.
vec3 room(vec3 r, float rough) {
  vec3 c = mix(vec3(0.10, 0.07, 0.22), vec3(0.62, 0.74, 1.0), smoothstep(-0.5, 0.9, -r.y));
  vec2 q = abs(r.xy - vec2(-0.62, -0.62)) - vec2(0.25, 0.17);
  float soft = 0.05 + rough * 0.35;
  return c + 26.0 * (1.0 - smoothstep(-soft, soft, max(q.x, q.y))) * smoothstep(-0.55, 0.1, r.z);
}

// Candy gloss for the coloured balls: saturated body, pale rim, one crisp window and a glint opposite it.
vec3 candy(vec2 p, vec3 base) {
  float edge = length(p), px = 1.5 / uRadius;
  float lit = 1.0 - smoothstep(0.0, 1.25, length(p - vec2(-0.26, -0.30)));
  float shade = smoothstep(0.62, 1.55, length(p - vec2(-0.34, -0.42)));
  vec3 c = mix(base, vec3(1.0), 0.34 * lit * lit);
  c = mix(c, base * base * 0.62, 0.80 * shade);
  // Light passing through gathers along the lower right, just inside the rim.
  c += base * 0.20 * smoothstep(0.62, 0.86, edge) * smoothstep(0.1, 0.9, dot(p, vec2(0.6, 0.8)));
  c = mix(c, mix(base, vec3(1.0), 0.42), 0.80 * smoothstep(0.91 - px, 0.94, edge));
  vec2 q = p - vec2(-0.37, -0.47);
  q = vec2(q.x * 0.79 - q.y * 0.61, q.x * 0.61 + q.y * 0.79) / vec2(0.31, 0.185);
  float window = 1.0 - smoothstep(1.0 - 6.0 * px, 1.0 + 3.0 * px, length(q));
  c = mix(c, vec3(1.0), window * mix(0.97, 0.66, smoothstep(-0.9, 0.9, q.y)));
  float glint = 1.0 - smoothstep(0.095 - px, 0.095 + px, length(p - vec2(0.42, 0.53)));
  return clamp(mix(c, vec3(1.0), glint * 0.62), 0.0, 1.0);
}

void main() {
  vec2 p = (FlutterFragCoord().xy - uCenter) / uRadius;
  float r2 = min(dot(p, p), 0.9999);
  vec3 n0 = vec3(p, sqrt(1.0 - r2));
  if (uMaterial < 2.5) {
    vec3 paint = uColorA;
    if (uMaterial > 1.5) paint = rainbow(p);
    else if (uMaterial > 0.5) paint = mix(uColorA, uColorB, smoothstep(-0.012, 0.012, p.x));
    fragColor = vec4(candy(p, paint), 1.0);
    return;
  }
  bool stone = uMaterial > 2.5 && uMaterial < 3.5;
  bool glass = uMaterial > 3.5 && uMaterial < 4.5;
  bool frozen = uMaterial > 4.5;

  // Procedural height field, turned into a normal map.
  float freq = stone ? 1.9 : frozen ? 2.6 : 1.6;
  float bump = stone ? 0.34 : frozen ? 0.10 : 0.012;
  float h = fbm(n0 * freq);
  const float e = 0.06;
  vec3 grad = vec3(fbm((n0 + vec3(e, 0, 0)) * freq), fbm((n0 + vec3(0, e, 0)) * freq), fbm((n0 + vec3(0, 0, e)) * freq)) - h;
  grad /= e;
  vec3 n = normalize(n0 - bump * (grad - n0 * dot(grad, n0)));

  // Roughness map from a second octave set.
  float wear = fbm(n0 * 6.0 + 21.0);
  float rough = stone ? 0.62 + 0.3 * wear : frozen ? 0.20 + 0.35 * wear : 0.17 + 0.14 * wear;

  vec3 base = linear(uColorA);
  if (stone) base *= 0.55 + 0.9 * h;

  float nv = max(n.z, 0.02), nl = dot(n, LIGHT);
  vec3 hv = normalize(LIGHT + vec3(0, 0, 1));
  float nh = max(dot(n, hv), 0.0), vh = max(hv.z, 0.0);
  float fresnel = pow(1.0 - max(n0.z, 0.0), 4.0);

  // Ambient occlusion: the underside sees less sky, and stone pits hold shadow.
  float ao = mix(0.35, 1.0, 0.5 - 0.5 * n0.y) * (stone ? smoothstep(0.2, 0.6, h) * 0.55 + 0.45 : 1.0);

  // Subsurface scattering: light wraps past the terminator and leaves on the far side.
  float wrap = stone ? 0.15 : 0.20;
  float diffuse = clamp((nl + wrap) / (1.0 + wrap), 0.0, 1.0);
  float exits = pow(clamp(dot(p, normalize(-LIGHT.xy)), 0.0, 1.0), 2.0) * (1.0 - 0.55 * fresnel);
  vec3 scatter = stone ? vec3(0.0) : base * exits * 0.22;
  // Light focused by the ball gathers inside it, opposite the lamp.
  float focus = exp(-7.0 * dot(p + LIGHT.xy * 0.72, p + LIGHT.xy * 0.72));
  if (!stone) scatter += (base + 0.04) * focus * 0.75;

  // GGX specular.
  float a = rough * rough, a2 = a * a;
  float d = a2 / (PI * pow(nh * nh * (a2 - 1.0) + 1.0, 2.0));
  float k = (rough + 1.0) * (rough + 1.0) / 8.0;
  float g = 1.0 / ((max(nl, 0.0) * (1.0 - k) + k) * (nv * (1.0 - k) + k));
  float f = 0.04 + 0.96 * pow(1.0 - vh, 5.0);
  float spec = min(d * g * f * 0.25 * max(nl, 0.0) * 3.0, 4.0);

  vec3 mirror = room(reflect(vec3(0, 0, -1), n), rough) * (0.04 + 0.22 * fresnel) * (stone ? 0.12 : 1.0);
  vec3 rim = mix(vec3(0.55, 0.70, 1.0), base, 0.7) * fresnel * (stone ? 0.10 : 0.5) * (0.55 + 0.45 * ao);

  vec3 color = base * (diffuse * 1.22 + 0.17 * ao) + scatter + mirror + rim + spec;
  float alpha = 1.0;

  if (glass) {
    color = base * (0.10 + 0.25 * exits) + mirror * 1.5 + rim * 1.6 + spec + vec3(0.8, 0.95, 1.0) * focus * 0.5;
    alpha = clamp(0.24 + 0.75 * fresnel + 0.8 * focus * 0.4 + dot(mirror + spec, vec3(0.33)), 0.0, 1.0);
  }
  if (frozen) {
    // Frost thickens at the edge; ridged noise draws cracks.
    float crack = 1.0 - smoothstep(0.0, 0.035, abs(noise(n0 * 3.1 + 5.0) - 0.5));
    float frost = clamp(smoothstep(0.25, 1.0, r2) * 0.75 + (wear - 0.45) * 0.7 + crack * 0.35, 0.0, 0.88);
    color = mix(color, vec3(0.62, 0.84, 1.0) * (0.45 + 0.75 * diffuse) + spec + mirror, frost);
  }

  // Tone map mostly on the brightest channel: a per-channel curve alone turns orange into yellow.
  color *= 0.95;
  float peak = max(max(color.r, color.g), max(color.b, 1e-4));
  vec3 kept = color * aces(vec3(peak)).r / peak;
  color = pow(mix(kept, aces(color), 0.25), vec3(1.0 / 2.2));
  // Filmic curves wash colour out; put back what tells the bubbles apart.
  float grey = dot(color, vec3(0.299, 0.587, 0.114));
  color = clamp(mix(vec3(grey), color, stone ? 1.0 : 1.08), 0.0, 1.0);
  fragColor = vec4(color * alpha, alpha);
}
