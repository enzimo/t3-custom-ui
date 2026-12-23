// Ray-traced Schwarzschild black hole with a volumetric, differentially rotating accretion disk.
// Units: the Schwarzschild radius is 1. The disk lies in the y = 0 plane.
#include <metal_stdlib>
using namespace metal;

struct Params {
  uint width, height, spp, sample;
  float time, loop, shutter, pad;
};

constant float PI = 3.14159265358979f;
constant float R_IN = 2.45f;
constant float R_OUT = 14.5f;
constant float SLAB = 2.25f;  // half thickness of the traced disk, in scale heights
constant float CAM_DIST = 34.0f;
constant float CAM_ELEV = 9.5f * PI / 180.0f;
constant float CAM_ROLL = 9.0f * PI / 180.0f;
constant float TAN_HALF_W = 0.405f;

// ---------- hashing and noise ----------
static uint pcg(uint v) {
  uint s = v * 747796405u + 2891336453u;
  uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
  return (w >> 22u) ^ w;
}
static uint hash3(int3 p) {
  return pcg(uint(p.x) + pcg(uint(p.y) + pcg(uint(p.z))));
}
// Cheaper mix for noise lattices, which make up most of the render time.
static uint lattice(uint x, uint y, uint z) {
  uint h = x * 0x9E3779B1u ^ y * 0x85EBCA77u ^ z * 0xC2B2AE3Du;
  h = (h ^ (h >> 15)) * 0x2C1B3C6Du;
  h = (h ^ (h >> 12)) * 0x297A2D39u;
  return h ^ (h >> 15);
}
static float unorm(uint h) { return float(h >> 8) * (1.0f / 16777216.0f); }

static float grad(uint h, float3 f) {
  // The 12 cube-edge gradients.
  uint k = h & 15u;
  float u = k < 8u ? f.x : f.y;
  float v = k < 4u ? f.y : (k == 12u || k == 14u ? f.x : f.z);
  return ((k & 1u) ? -u : u) + ((k & 2u) ? -v : v);
}

// Gradient noise, periodic in x with integer period `wrap`, so it closes around the disk.
static float noise(float3 p, int wrap, int seed) {
  float3 fl = floor(p);
  int3 i = int3(fl);
  float3 f = p - fl;
  float3 u = f * f * f * (f * (f * 6.0f - 15.0f) + 10.0f);
  int x0 = ((i.x % wrap) + wrap) % wrap;
  int x1 = (x0 + 1) % wrap;
  int z = i.z + seed * 1013;
  float r[8];
  for (int k = 0; k < 8; k++) {
    int3 c = int3(k & 1, (k >> 1) & 1, (k >> 2) & 1);
    r[k] = grad(lattice(uint(c.x ? x1 : x0), uint(i.y + c.y), uint(z + c.z)), f - float3(c));
  }
  return mix(mix(mix(r[0], r[1], u.x), mix(r[2], r[3], u.x), u.y),
             mix(mix(r[4], r[5], u.x), mix(r[6], r[7], u.x), u.y), u.z);
}

// ---------- disk ----------
static float omega(float r) { return 0.28f * pow(max(r, 2.2f) / 3.0f, -1.35f); }
static float scaleHeight(float r) { return 0.05f + 0.020f * r; }

struct Gas { float a, rr, body, strand, dust; };

constant int GAS_M[6] = {5, 9, 15, 25, 41, 67};
constant float GAS_FR[6] = {0.85f, 1.8f, 3.7f, 7.2f, 13.5f, 24.0f};
constant float GAS_AM[6] = {1.0f, 0.72f, 0.52f, 0.68f, 0.51f, 0.374f};

static float octave(float a, float rr, float y, int k, int seed) {
  return GAS_AM[k] * noise(float3(a * float(GAS_M[k]), rr * GAS_FR[k], y * (1.0f + 0.62f * GAS_FR[k])), GAS_M[k], seed + k * 7);
}

// One generation of gas, wound up by `tau` seconds of differential rotation: first the broad shapes.
static void gasBody(thread Gas &g, float r, float phi, float y, float tau, int seed) {
  float a = (phi - omega(r) * tau) / (2.0f * PI);
  g.a = a - floor(a);
  g.rr = r + 0.75f * noise(float3(g.a * 4.0f, r * 0.45f, 3.7f), 4, seed + 40);
  g.body = 0;
  for (int k = 0; k < 3; k++) g.body += octave(g.a, g.rr, y, k, seed);
}

// Then the filaments and dust, only where there is gas to show them.
static void gasDetail(thread Gas &g, float y, int seed) {
  g.strand = 0;
  for (int k = 3; k < 6; k++) g.strand += octave(g.a, g.rr, y, k, seed);
  g.dust = noise(float3(g.a * 7.0f, g.rr * 1.5f, y * 1.9f + 11.0f), 7, seed + 71)
         + 0.55f * noise(float3(g.a * 16.0f, g.rr * 3.9f, y * 3.2f + 5.0f), 16, seed + 73);
}

// Blackbody-like ramp, held to ember, gold and warm white.
static float3 gold(float t) {
  const float3 c0 = float3(0.38f, 0.060f, 0.006f);
  const float3 c1 = float3(1.00f, 0.238f, 0.022f);
  const float3 c2 = float3(1.00f, 0.352f, 0.044f);
  const float3 c3 = float3(1.00f, 0.488f, 0.115f);
  const float3 c4 = float3(1.00f, 0.720f, 0.365f);
  t = clamp(t, 0.0f, 1.0f) * 4.0f;
  if (t < 1) return mix(c0, c1, t);
  if (t < 2) return mix(c1, c2, t - 1);
  if (t < 3) return mix(c2, c3, t - 2);
  return mix(c3, c4, t - 3);
}

static void disk(float3 p, float3 v, float time, float loop, thread float3 &emit, thread float &kappa) {
  emit = 0; kappa = 0;
  float r = length(p.xz);
  if (r < R_IN || r > R_OUT) return;
  float h = scaleHeight(r);
  float yh = p.y / h;
  if (abs(yh) > SLAB) return;
  float phi = atan2(p.z, p.x);

  float inner = smoothstep(R_IN, 3.35f, r);
  float x = (r - 3.0f) / (R_OUT - 3.0f);
  float envelope = inner * pow(saturate(1.0f - x), 1.7f) * exp(-yh * yh * 1.15f);
  if (envelope < 0.0015f) return;

  // Two generations of gas, half a loop apart. Each is born and dies at zero weight, and the squared
  // weights sum to 1, so contrast stays constant and the last frame meets the first.
  Gas layer[2];
  float w[2];
  float body = 0, strand = 0, dust = 0;
  for (int i = 0; i < 2; i++) {
    float life = fract(time / loop + 0.5f * float(i));
    w[i] = sin(PI * life);
    if (w[i] < 0.003f) continue;
    gasBody(layer[i], r, phi, p.y, 5.0f + life * loop, 3 + i * 200);
    body += w[i] * layer[i].body;
  }
  float rings = 0.80f + 0.34f * noise(float3(0.5f, r * 2.1f, 0.5f), 1, 900)
                      + 0.22f * noise(float3(0.5f, r * 6.3f, 0.5f), 1, 901);
  // Gas thins into separate wisps toward the rim.
  float thin = mix(0.22f, 1.25f, smoothstep(0.05f, 0.9f, x));
  float base = exp(2.5f * body - 0.15f) * rings;
  if (base * exp(1.5f * 0.95f) < thin) return;  // No filament is strong enough to show here.
  for (int i = 0; i < 2; i++) {
    if (w[i] < 0.003f) continue;
    gasDetail(layer[i], p.y, 3 + i * 200);
    strand += w[i] * layer[i].strand;
    dust += w[i] * layer[i].dust;
  }
  float dens = max(0.0f, base * exp(1.5f * strand) - thin);
  float rho = dens * envelope;
  if (rho < 1e-4f) return;
  float lane = smoothstep(0.05f, 0.55f, dust) * smoothstep(3.6f, 6.0f, r);

  // Orbital motion: Doppler shift and beaming, softened so both sides stay visible.
  float beta = min(sqrt(0.5f / max(r - 1.0f, 0.6f)), 0.62f);
  float3 orbit = normalize(float3(-p.z, 0, p.x));
  float gamma = 1.0f / sqrt(1.0f - beta * beta);
  float shift = sqrt(max(1.0f - 1.0f / r, 0.02f)) / (gamma * (1.0f + beta * dot(orbit, normalize(v))));
  float beam = pow(shift, 1.0f);

  float strands = exp(1.9f * strand + 1.0f * body - 0.1f);
  float heat = pow(3.1f / max(r, 3.1f), 0.72f);
  float temp = heat * 0.80f * pow(shift, 0.55f) + 0.09f * (strands - 1.0f);
  float power = 2.5f * pow(3.1f / max(r, 3.1f), 1.75f) + 0.05f;
  emit = gold(temp) * power * beam * strands * (1.0f - 0.82f * lane);
  kappa = rho * (1.5f + 2.6f * lane);
}

// ---------- sky ----------
static float3 stars(float3 d, float scale, float density, float size, float time, float loop, int seed) {
  float3 q = d * scale;
  int3 c = int3(floor(q));
  uint h = hash3(c + int3(seed * 71));
  if (unorm(h) > density) return 0;
  uint h1 = pcg(h), h2 = pcg(h1), h3 = pcg(h2), h4 = pcg(h3);
  float3 s = normalize(float3(c) + 0.25f + 0.5f * float3(unorm(h1), unorm(h2), unorm(h3)));
  float3 edge = abs(fract(s * scale) - 0.5f);
  if (any(int3(floor(s * scale)) != c) || max(edge.x, max(edge.y, edge.z)) > 0.42f) return 0;
  float dist = length(cross(d, s));
  float mag = pow(unorm(h4), 5.0f);
  float cycles = 1.0f + float(h4 % 3u);
  float twinkle = 0.84f + 0.16f * sin(2.0f * PI * (cycles * time / loop + unorm(pcg(h4))));
  float3 tint = mix(float3(0.62f, 0.78f, 1.0f), float3(1.0f, 0.84f, 0.62f), unorm(pcg(h4 + 9u)));
  return tint * twinkle * (0.12f + 2.4f * mag) * exp(-dist * dist / (size * size));
}

// Stars follow the straight view ray, not the bent one. Lensed stars smear into streaks that read
// as scratches; `bend` fades them out where that would be noticeably wrong.
static float3 sky(float3 view, float bend, float time, float loop) {
  float n = noise(view * 3.1f + 7.0f, 1 << 20, 500) + 0.5f * noise(view * 6.4f + 3.0f, 1 << 20, 501);
  float3 c = mix(float3(0.0017f, 0.0032f, 0.0060f), float3(0.0032f, 0.0066f, 0.0128f), smoothstep(-0.6f, 0.8f, n));
  float clear = 1.0f - smoothstep(0.25f, 0.6f, bend);
  c += clear * stars(view, 60.0f, 0.075f, 0.00046f, time, loop, 1);
  c += clear * 0.45f * stars(view, 120.0f, 0.075f, 0.00034f, time, loop, 2);
  return c;
}

// ---------- tracing ----------
kernel void trace(texture2d<float, access::read_write> acc [[texture(0)]],
                  constant Params &P [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
  if (id.x >= P.width || id.y >= P.height) return;
  // R2 sequence, rotated per pixel. Jitters position, ray start and shutter time.
  uint ph = pcg(id.x + pcg(id.y * 7919u));
  float n = float(P.sample);
  float2 j = fract(0.5f + n * float2(0.7548776662f, 0.5698402910f));
  float jStart = fract(unorm(ph) + n * 0.6180339887f);
  float jTime = fract(unorm(pcg(ph)) + n * 0.4142135624f);
  float time = P.time + (jTime - 0.5f) * P.shutter;

  float2 uv = (float2(id) + j) / float2(P.width, P.height) * 2.0f - 1.0f;
  uv *= float2(TAN_HALF_W, -TAN_HALF_W * float(P.height) / float(P.width));
  float cr = cos(CAM_ROLL), sr = sin(CAM_ROLL);
  uv = float2(cr * uv.x + sr * uv.y, -sr * uv.x + cr * uv.y);

  float3 p = CAM_DIST * float3(0, sin(CAM_ELEV), -cos(CAM_ELEV));
  float3 fwd = normalize(-p);
  float3 right = normalize(cross(float3(0, 1, 0), fwd));
  float3 up = cross(fwd, right);
  float3 v = normalize(fwd + uv.x * right + uv.y * up);

  float3 view = v;
  float3 h = cross(p, v);
  float h2 = dot(h, h);
  float3 color = 0;
  float trans = 1;
  bool captured = false;
  bool first = true;

  for (int i = 0; i < 900; i++) {
    float r2 = dot(p, p), r = sqrt(r2);
    if (r < 1.01f) { captured = true; break; }
    if (r > CAM_DIST + 2.0f && dot(p, v) > 0) break;
    float ds = clamp(0.075f * r, 0.02f, 2.0f);
    float rc = length(p.xz);
    bool near = rc > R_IN - 0.6f && rc < R_OUT + 0.6f;
    if (near) {
      float sh = scaleHeight(rc);
      float gap = abs(p.y) - SLAB * sh;
      float fine = 0.52f * sh;
      ds = min(ds, gap > 0 ? max(fine, 0.7f * gap / max(abs(v.y), 0.15f)) : fine);
    }
    if (first) { ds *= jStart; first = false; }

    float3 a0 = -1.5f * h2 * p / (r2 * r2 * r);
    float3 pn = p + v * ds + 0.5f * a0 * ds * ds;
    float rn2 = dot(pn, pn);
    float3 a1 = -1.5f * h2 * pn / (rn2 * rn2 * sqrt(rn2));
    float3 vn = v + 0.5f * (a0 + a1) * ds;

    if (near) {
      float3 e; float k;
      float3 mid = mix(p, pn, jStart);
      disk(mid, vn, time, P.loop, e, k);
      if (k > 0) {
        float opacity = 1.0f - exp(-k * ds);
        color += trans * opacity * e;
        trans *= 1.0f - opacity;
        if (trans < 0.004f) break;
      }
    }
    p = pn; v = vn;
  }
  if (!captured && trans > 0.004f) color += trans * sky(view, length(normalize(v) - view), time, P.loop);

  // Keeps a single hot sample from sparkling.
  float peak = max(color.r, max(color.g, color.b));
  color *= 1.0f / (1.0f + peak / 24.0f);
  float4 prev = P.sample == 0 ? float4(0) : acc.read(id);
  acc.write(prev + float4(color / float(P.spp), 0), id);
}

// ---------- finishing ----------
kernel void finish(texture2d<float, access::read> hdr [[texture(0)]],
                   texture2d<float, access::read> b0 [[texture(1)]],
                   texture2d<float, access::read> b1 [[texture(2)]],
                   texture2d<float, access::read> b2 [[texture(3)]],
                   texture2d<float, access::read> b3 [[texture(4)]],
                   device ushort *out [[buffer(1)]],
                   constant Params &P [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
  if (id.x >= P.width || id.y >= P.height) return;
  float3 c = hdr.read(id).rgb * 0.86f;
  c += 0.10f * b0.read(id).rgb + 0.06f * b1.read(id).rgb + 0.030f * b2.read(id).rgb + 0.016f * b3.read(id).rgb;
  c *= 1.05f;
  // Filmic shoulder on luminance, mixed with per-channel, so highlights stay gold and do not clip.
  float l = dot(c, float3(0.2126f, 0.7152f, 0.0722f));
  float3 perChannel = 1.0f - exp(-c);
  float3 perLum = c * ((1.0f - exp(-l)) / max(l, 1e-5f));
  c = saturate(mix(perLum, perChannel, 0.45f));
  // The app lays a navy shade over this, which drains warm colors. Push only the warm ones back.
  float grey = dot(c, float3(0.2126f, 0.7152f, 0.0722f));
  c = saturate(mix(float3(grey), c, 1.0f + 0.10f * smoothstep(0.0f, 0.06f, c.r - c.b)));
  c = select(1.055f * pow(c, 1.0f / 2.4f) - 0.055f, 12.92f * c, c < 0.0031308f);
  uint o = (id.y * P.width + id.x) * 3u;
  for (int k = 0; k < 3; k++) out[o + k] = ushort(c[k] * 65535.0f + 0.5f);
}
