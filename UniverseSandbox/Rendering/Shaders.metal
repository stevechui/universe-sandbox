#include <metal_stdlib>
using namespace metal;

// MARK: - Shared structs (must match RenderTypes.swift)

struct Uniforms {
    float2 viewport;     // points
    float time;          // seconds (real time)
    float pixelScale;    // points → pixels
    float4 parallax;     // xy: camera parallax offset, z: log10 zoom, w: unused
};

struct BodyInstance {
    float2 center;       // points, top-left origin
    float radius;        // points
    float kind;          // BodyClass.shaderIndex
    float4 color;        // rgb surface tint, a = rotation phase
    float4 glow;         // rgb atmosphere/corona, a = atmosphere strength 0…1
    float4 light;        // xyz light dir (view space), w = light intensity
    float4 params;       // x seed, y temperature K, z water fraction, w ice-cap amount
    float4 params2;      // x halo scale, y selected, z storm (GRS) flag, w molten glow
};

struct ShapeInstance {
    float4 a;
    float4 b;
    float4 color;        // premultiplied by the shader; a = opacity
    float4 params;       // x kind, y/z/w per-kind
};

// MARK: - Noise

static float hash31(float3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

static float3 hash33(float3 p) {
    p = fract(p * float3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yxx) * p.zyx);
}

static float hash21(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

static float vnoise(float3 p) {
    float3 i = floor(p);
    float3 f = fract(p);
    float3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float n000 = hash31(i);
    float n100 = hash31(i + float3(1, 0, 0));
    float n010 = hash31(i + float3(0, 1, 0));
    float n110 = hash31(i + float3(1, 1, 0));
    float n001 = hash31(i + float3(0, 0, 1));
    float n101 = hash31(i + float3(1, 0, 1));
    float n011 = hash31(i + float3(0, 1, 1));
    float n111 = hash31(i + float3(1, 1, 1));
    return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
               mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

static float fbm(float3 p, int octaves) {
    float sum = 0.0, amp = 0.5;
    for (int i = 0; i < octaves; i++) {
        sum += amp * vnoise(p);
        p = p * 2.03 + float3(1.7, 9.2, 3.1);
        amp *= 0.5;
    }
    return sum;
}

/// Ridged multifractal for mountain ranges and fissures.
static float ridged(float3 p, int octaves) {
    float sum = 0.0, amp = 0.5;
    for (int i = 0; i < octaves; i++) {
        float n = 1.0 - abs(vnoise(p) * 2.0 - 1.0);
        sum += amp * n * n;
        p = p * 2.1 + float3(3.1, 1.3, 7.7);
        amp *= 0.5;
    }
    return sum;
}

/// Voronoi: returns (F1 distance, cell hash).
static float2 voronoi(float3 p) {
    float3 i = floor(p);
    float3 f = fract(p);
    float best = 8.0;
    float id = 0.0;
    for (int z = -1; z <= 1; z++)
    for (int y = -1; y <= 1; y++)
    for (int x = -1; x <= 1; x++) {
        float3 g = float3(x, y, z);
        float3 o = hash33(i + g);
        float3 r = g + o - f;
        float d = dot(r, r);
        if (d < best) { best = d; id = hash31(i + g + 17.0); }
    }
    return float2(sqrt(best), id);
}

/// Crater field: darkened floors with bright raised rims.
static float craters(float3 p) {
    float2 v = voronoi(p);
    float size = 0.25 + 0.3 * v.y;
    float d = v.x / size;
    float floorDark = smoothstep(1.0, 0.6, d) * 0.35;
    float rim = smoothstep(0.75, 1.0, d) * smoothstep(1.25, 1.0, d) * 0.45;
    return rim - floorDark;
}

static float3 blackbodyTint(float t) {
    // Compact approximation for glowing lava / hot rock.
    float x = clamp((t - 700.0) / 2500.0, 0.0, 1.0);
    return mix(float3(0.8, 0.12, 0.02), float3(1.0, 0.85, 0.45), x);
}

// MARK: - Background starfield

struct BGOut {
    float4 position [[position]];
    float2 uv;
};

vertex BGOut background_vertex(uint vid [[vertex_id]], constant Uniforms &u [[buffer(1)]]) {
    float2 pos[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    BGOut o;
    o.position = float4(pos[vid], 0, 1);
    o.uv = (pos[vid] * float2(0.5, -0.5) + 0.5) * u.viewport;
    return o;
}

fragment float4 background_fragment(BGOut in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
    float3 col = float3(0.004, 0.006, 0.014);
    // Faint nebula wash.
    float2 np = (in.uv + u.parallax.xy * 0.05) / 900.0;
    float neb = fbm(float3(np, 3.7), 4);
    float neb2 = fbm(float3(np * 1.7 + 4.0, 9.1), 4);
    col += float3(0.10, 0.04, 0.16) * smoothstep(0.45, 0.85, neb) * 0.6;
    col += float3(0.02, 0.07, 0.14) * smoothstep(0.5, 0.9, neb2) * 0.6;
    // Three parallax star layers.
    for (int layer = 0; layer < 3; layer++) {
        float scale = 34.0 + float(layer) * 26.0;
        float speed = 0.02 + float(layer) * 0.035;
        float2 p = (in.uv + u.parallax.xy * speed) / scale;
        float2 cell = floor(p);
        float2 f = fract(p);
        float h = hash21(cell + float(layer) * 13.1);
        if (h > 0.55) {
            float2 sp = float2(hash21(cell + 1.3), hash21(cell + 7.9)) * 0.8 + 0.1;
            float d = length(f - sp) * scale;
            float size = 0.6 + 1.4 * pow(hash21(cell + 3.3), 6.0);
            float twinkle = 0.75 + 0.25 * sin(u.time * (1.0 + h * 3.0) + h * 40.0);
            float b = smoothstep(size, 0.0, d) * twinkle * (0.35 + 0.65 * h);
            float t = hash21(cell + 5.5);
            float3 tint = mix(float3(0.7, 0.8, 1.0), float3(1.0, 0.85, 0.65), t);
            col += tint * b;
        }
    }
    return float4(col, 1.0);
}

// MARK: - Celestial bodies (sphere impostors)

struct BodyOut {
    float4 position [[position]];
    float2 local;   // in units of the body radius
    uint iid [[flat]];
};

vertex BodyOut body_vertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                           const device BodyInstance *bodies [[buffer(0)]],
                           constant Uniforms &u [[buffer(1)]]) {
    float2 corners[4] = { float2(-1, -1), float2(1, -1), float2(-1, 1), float2(1, 1) };
    BodyInstance b = bodies[iid];
    float halo = b.params2.x;
    float2 c = corners[vid] * halo;
    float2 pt = b.center + c * b.radius;
    float2 ndc = float2(pt.x / u.viewport.x * 2.0 - 1.0, 1.0 - pt.y / u.viewport.y * 2.0);
    BodyOut o;
    o.position = float4(ndc, 0, 1);
    o.local = c;
    o.iid = iid;
    return o;
}

static float3 rotateY(float3 v, float a) {
    float c = cos(a), s = sin(a);
    return float3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

static float3 rotateZ(float3 v, float a) {
    float c = cos(a), s = sin(a);
    return float3(c * v.x - s * v.y, s * v.x + c * v.y, v.z);
}

fragment float4 body_fragment(BodyOut in [[stage_in]],
                              const device BodyInstance *bodies [[buffer(0)]],
                              constant Uniforms &u [[buffer(1)]]) {
    BodyInstance b = bodies[in.iid];
    int kind = int(b.kind + 0.5);
    float2 p = in.local;
    float d = length(p);
    float seed = b.params.x;
    float temp = b.params.y;
    float water = b.params.z;
    float pxSize = 1.5 / max(b.radius * u.pixelScale, 1.0);  // antialias width in radius units
    float3 base = b.color.rgb;
    float3 glowCol = b.glow.rgb;
    float atmo = b.glow.a;

    // Irregular asteroid silhouette.
    float edge = 1.0;
    if (kind == 8) {
        float ang = atan2(p.y, p.x);
        edge = 1.0 - 0.22 * fbm(float3(cos(ang) * 1.6, sin(ang) * 1.6, seed * 0.37), 3);
    }

    float4 outCol = float4(0);

    // ---------- Outside the disk: halos, coronae, atmospheres, selection ring ----------
    if (d > edge) {
        float3 add = float3(0);
        if (kind == 0) {          // star corona
            float k = d - 1.0;
            float corona = exp(-k * 3.2) * 0.9 + exp(-k * 0.9) * 0.25;
            float rays = 0.85 + 0.15 * fbm(float3(normalize(p) * 3.0, u.time * 0.15 + seed), 3);
            add += glowCol * corona * rays;
        } else if (kind == 6) {   // brown dwarf dim glow
            add += glowCol * exp(-(d - 1.0) * 6.0) * 0.45;
        } else if (kind == 1) {   // black hole: photon ring and lensing glow
            float ring = exp(-pow((d - 1.5) * 9.0, 2.0)) * 0.9;
            float lens = exp(-(d - 1.0) * 1.8) * 0.15;
            add += glowCol * (ring + lens);
        } else if (kind == 9) {   // comet coma
            add += glowCol * exp(-(d - 1.0) * 1.4) * 0.6;
        } else if (atmo > 0.0) {  // atmospheric rim
            float k = (d - 1.0) / 0.12;
            float lit = clamp(dot(normalize(float3(p.x, -p.y, 0.0)), b.light.xyz) * 0.5 + 0.6, 0.15, 1.0);
            add += glowCol * exp(-k * 2.5) * atmo * 0.8 * lit;
        }
        if (b.params2.y > 0.5) {  // selection ring
            float r = abs(d - (edge + 0.12 + 4.0 * pxSize));
            float a = smoothstep(2.0 * pxSize, 0.0, r) * (0.65 + 0.35 * sin(u.time * 4.0));
            add += float3(0.45, 0.85, 1.0) * a;
            outCol.a = max(outCol.a, a * 0.5);
        }
        // Fade to zero before the quad edge so halos never show a square border.
        float halo = b.params2.x;
        add *= smoothstep(halo, halo * 0.75, d);
        // Additive output (alpha 0 keeps blending additive with premultiplied alpha).
        return float4(add, outCol.a);
    }

    // ---------- Inside the disk ----------
    float alpha = smoothstep(edge, edge - pxSize, d);
    float z = sqrt(max(0.0, 1.0 - d * d));
    float3 n = float3(p.x, -p.y, z);                         // view-space normal (y up)
    float3 s = rotateZ(n, 0.41);                             // axial tilt
    s = rotateY(s, b.color.a);                               // spin
    float lat = s.y;                                         // -1…1
    float3 sp = s + float3(seed * 0.173, seed * 0.311, seed * 0.097);
    float3 L = b.light.xyz;
    float lightAmt = b.light.w;
    float diffuse = max(0.0, dot(n, L));
    float terminator = smoothstep(-0.08, 0.25, dot(n, L));

    float3 albedo = base;
    float3 emissive = float3(0);
    float spec = 0.0;
    float3 clouds = float3(0);
    float cloudA = 0.0;

    if (kind == 0) {
        // Solar photosphere: granulation, faculae, sunspots and limb darkening.
        float g = fbm(sp * 18.0 + float3(0, 0, u.time * 0.08), 4);
        float cells = voronoi(sp * 22.0 + u.time * 0.03).x;
        float gran = 0.75 + 0.35 * g + 0.15 * smoothstep(0.2, 0.6, cells);
        float spots = smoothstep(0.72, 0.78, fbm(sp * 3.0 + 11.0, 3)) * smoothstep(0.55, 0.1, abs(lat));
        float limb = 0.45 + 0.55 * pow(z, 0.45);
        emissive = base * gran * limb * (1.0 - spots * 0.8) * 1.15;
        emissive += glowCol * (1.0 - z) * 0.35;
        return float4(emissive * alpha, alpha);
    }
    if (kind == 1) {
        // Event horizon.
        return float4(0, 0, 0, alpha);
    }
    if (kind == 6) {
        // Brown dwarf: banded, self-luminous dim ember.
        float t = fbm(float3(lat * 3.0, sp.x * 0.6, sp.z * 0.6) + seed, 4);
        float bands = sin(lat * 18.0 + t * 6.0) * 0.5 + 0.5;
        albedo = mix(base * 0.6, base * 1.25, bands);
        emissive = glowCol * (0.25 + 0.25 * bands) * (0.5 + 0.5 * z);
    } else if (kind == 4 || kind == 5) {
        // Gas / ice giants: latitudinal bands with turbulent shear and storms.
        bool ice = kind == 5;
        float turb = fbm(float3(sp.x * 2.0, lat * 12.0, sp.z * 2.0), 5);
        float warped = lat * (ice ? 6.0 : 14.0) + turb * (ice ? 1.2 : 3.2);
        float bands = sin(warped) * 0.5 + 0.5;
        float fine = sin(warped * 3.7 + turb * 4.0) * 0.5 + 0.5;
        float3 light = min(base * 1.3 + 0.08, float3(1.0));
        float3 dark = base * (ice ? 0.82 : 0.62) * float3(1.0, 0.92, 0.85);
        albedo = mix(dark, light, bands * 0.75 + fine * 0.25);
        if (!ice) {
            albedo = mix(albedo, float3(0.95, 0.93, 0.88), smoothstep(0.75, 0.95, bands) * 0.35);
        }
        // Great Red Spot / storm ovals.
        if (b.params2.z > 0.5) {
            float3 spotCenter = normalize(float3(0.0, -0.36, 1.0));
            float3 q = s - spotCenter;
            float e = length(float2(q.x / 1.7, q.y / 0.85 + q.z * 0.2));
            float spot = smoothstep(0.17, 0.11, e);
            float swirl = fbm(float3(q.xy * 14.0, seed), 3);
            albedo = mix(albedo, float3(0.75, 0.33, 0.2) * (0.8 + 0.4 * swirl), spot * 0.9);
        } else if (!ice) {
            float storms = smoothstep(0.82, 0.9, fbm(sp * 4.0 + 5.0, 3));
            albedo = mix(albedo, float3(0.96, 0.92, 0.86), storms * 0.6);
        }
        // Polar haze.
        albedo = mix(albedo, base * 0.7 + 0.05, smoothstep(0.78, 0.98, abs(lat)) * 0.5);
    } else if (kind == 7 || kind == 8 || kind == 9) {
        // Moons, asteroids, comet nuclei: maria + craters.
        float mare = smoothstep(0.45, 0.62, fbm(sp * 2.2, 4));
        float cr = craters(sp * 6.0) + 0.5 * craters(sp * 14.0 + 3.0) + 0.25 * craters(sp * 30.0 + 7.0);
        float rough = fbm(sp * 20.0, 3);
        albedo = base * (0.75 + 0.35 * rough - mare * 0.28) + cr * 0.22;
        if (kind == 9) { albedo *= 0.55; }
        if (water > 0.001) {
            // Icy moons (Europa-like) with lineae.
            float lines = smoothstep(0.03, 0.0, abs(fbm(sp * 5.0, 4) - 0.5));
            albedo = mix(albedo, float3(0.88, 0.86, 0.82), clamp(water * 3.0, 0.0, 0.8));
            albedo = mix(albedo, float3(0.55, 0.35, 0.25), lines * 0.6);
        }
    } else {
        // Rocky / ocean worlds: continents, coastal shelves, mountains, ice caps, clouds.
        float h = fbm(sp * 1.6, 6);
        h += 0.25 * (ridged(sp * 3.2 + 2.0, 4) - 0.35);
        float sea = (water > 0.0) ? mix(0.30, 0.62, clamp(water, 0.0, 1.0)) : -1.0;
        bool frozen = temp < 140.0;
        float3 lowland = mix(base * 0.85, float3(0.18, 0.38, 0.14), kind == 3 ? 0.7 : 0.0);
        float desert = smoothstep(0.55, 0.75, fbm(sp * 2.4 + 9.0, 3)) * smoothstep(0.65, 0.1, abs(lat));
        lowland = mix(lowland, float3(0.72, 0.6, 0.4), desert * (kind == 3 ? 0.7 : 0.2));
        float3 highland = mix(base * 0.6, float3(0.45, 0.38, 0.3), 0.5);
        float elev = clamp((h - max(sea, 0.35)) / 0.35, 0.0, 1.0);
        albedo = mix(lowland, highland, elev);
        albedo = mix(albedo, float3(0.92, 0.92, 0.95), smoothstep(0.85, 1.0, elev) * 0.6);   // snowy peaks
        albedo *= 0.85 + 0.3 * fbm(sp * 12.0, 3);
        if (h < sea) {
            float depth = clamp((sea - h) / 0.25, 0.0, 1.0);
            float3 shelf = float3(0.12, 0.45, 0.55);
            float3 deep = float3(0.02, 0.09, 0.28);
            albedo = mix(shelf, deep, smoothstep(0.0, 0.6, depth));
            spec = 1.0;
            if (temp < 273.0) {           // frozen ocean
                albedo = mix(albedo, float3(0.82, 0.9, 0.97), smoothstep(273.0, 230.0, temp));
                spec = 0.3;
            }
        }
        // Polar ice caps grow as the planet cools.
        float capLat = clamp(0.92 - b.params.w * 0.6, 0.15, 1.1);
        float capNoise = fbm(sp * 6.0, 3) * 0.12;
        float cap = smoothstep(capLat, capLat + 0.04, abs(lat) + capNoise);
        albedo = mix(albedo, float3(0.94, 0.96, 1.0), cap);
        if (frozen) {
            float cracks = smoothstep(0.03, 0.0, abs(fbm(sp * 7.0, 4) - 0.5));
            albedo = mix(albedo, float3(0.78, 0.88, 0.98), smoothstep(140.0, 70.0, temp) * 0.85);
            albedo = mix(albedo, float3(0.45, 0.6, 0.8), cracks * 0.5);
        }
        // Cyclonic clouds.
        if (atmo > 0.05 && temp < 600.0) {
            float3 cs = rotateY(s, u.time * 0.02) * 2.2 + float3(seed);
            float swirlAng = fbm(cs * 0.7, 2) * 6.0;
            float3 cw = cs + float3(cos(swirlAng), 0.0, sin(swirlAng)) * 0.25;
            float c = fbm(cw * 1.8 + float3(0, lat * 2.0, 0), 5);
            cloudA = smoothstep(0.48, 0.72, c) * clamp(atmo * 1.4, 0.0, 0.9);
            clouds = float3(0.97);
        } else if (atmo > 0.4) {
            // Thick hot atmosphere (Venus-like haze).
            float c = fbm(float3(sp.x * 3.0, lat * 9.0, sp.z * 3.0), 4);
            albedo = mix(albedo, glowCol * (0.85 + 0.25 * c), clamp(atmo, 0.0, 0.95));
        }
    }

    // Molten fissures and glowing magma (> 750 K) on solid bodies.
    if (kind >= 2 && kind != 4 && kind != 5 && kind != 6 && temp > 750.0) {
        float heat = smoothstep(750.0, 1600.0, temp);
        float fiss = ridged(sp * 4.0 + 13.0, 4);
        float cracks = smoothstep(0.55 - heat * 0.35, 0.8, fiss);
        float3 lava = blackbodyTint(temp);
        emissive += lava * (cracks * (0.6 + 0.9 * heat) + heat * heat * 0.6);
        albedo *= 1.0 - heat * 0.6;
        cloudA *= 1.0 - heat;
    }

    // Lighting.
    float ambient = 0.025;
    float3 litCol = albedo * (ambient + diffuse * lightAmt * terminator);
    if (spec > 0.0 && lightAmt > 0.0) {
        float3 h = normalize(L + float3(0, 0, 1));
        litCol += float3(1.0, 0.95, 0.85) * pow(max(0.0, dot(n, h)), 60.0) * 0.5 * spec * terminator * lightAmt;
    }
    litCol = mix(litCol, clouds * (ambient + diffuse * lightAmt * terminator), cloudA);
    // Atmospheric scattering at the limb (day side).
    litCol += glowCol * pow(1.0 - z, 3.0) * atmo * 0.6 * (0.2 + 0.8 * terminator) * max(lightAmt, 0.15);
    // Night side: faint city lights on inhabited ocean worlds.
    if (kind == 3 && b.params2.w > 0.5) {
        float city = smoothstep(0.82, 0.9, fbm(sp * 25.0, 2)) * (1.0 - terminator);
        litCol += float3(1.0, 0.75, 0.4) * city * 0.35;
    }
    litCol += emissive;
    return float4(litCol * alpha, alpha);
}

// MARK: - Shapes (segments, rings, particles, beams)

struct ShapeOut {
    float4 position [[position]];
    float2 local;      // points relative to the shape's reference point
    uint iid [[flat]];
};

vertex ShapeOut shape_vertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                             const device ShapeInstance *shapes [[buffer(0)]],
                             constant Uniforms &u [[buffer(1)]]) {
    float2 corners[4] = { float2(-1, -1), float2(1, -1), float2(-1, 1), float2(1, 1) };
    ShapeInstance s = shapes[iid];
    int kind = int(s.params.x + 0.5);
    float2 c = corners[vid];
    float2 pt;
    float2 local;
    if (kind == 0 || kind == 5) {
        // Oriented segment / beam: local.x along the segment, local.y across.
        float2 p0 = s.a.xy, p1 = s.a.zw;
        float2 dir = p1 - p0;
        float len = max(length(dir), 0.001);
        dir /= len;
        float2 nrm = float2(-dir.y, dir.x);
        float w = max(s.params.y, s.params.z) + 2.0;
        float along = (c.x * 0.5 + 0.5) * (len + 2.0 * w) - w;
        float across = c.y * w;
        pt = p0 + dir * along + nrm * across;
        local = float2(along, across);
    } else if (kind == 4) {
        // Planetary ring ellipse.
        float outer = s.a.w;
        float tilt = s.params.y;
        local = c * float2(outer, outer * tilt) * 1.02;
        pt = s.a.xy + local;
    } else {
        float ext = (kind == 1) ? s.a.w + s.params.y + 2.0 : s.a.z + s.a.w + 2.0;
        if (kind == 2) ext = s.a.z * 3.0;
        local = c * ext;
        pt = s.a.xy + local;
    }
    float2 ndc = float2(pt.x / u.viewport.x * 2.0 - 1.0, 1.0 - pt.y / u.viewport.y * 2.0);
    ShapeOut o;
    o.position = float4(ndc, 0, 1);
    o.local = local;
    o.iid = iid;
    return o;
}

fragment float4 shape_fragment(ShapeOut in [[stage_in]],
                               const device ShapeInstance *shapes [[buffer(0)]],
                               constant Uniforms &u [[buffer(1)]]) {
    ShapeInstance s = shapes[in.iid];
    int kind = int(s.params.x + 0.5);
    float aa = 1.0 / u.pixelScale;
    float a = 0.0;
    bool additive = false;

    if (kind == 0) {
        // Line segment, optional dashes. a = (p0, p1), params.y = width, z = dash, w = dash phase.
        float len = length(s.a.zw - s.a.xy);
        float w = s.params.y * 0.5;
        float along = in.local.x;
        float dx = max(0.0, max(-along, along - len));
        float dist = length(float2(dx, in.local.y));
        a = smoothstep(w + aa, w - aa, dist);
        if (s.params.z > 0.0) {
            float m = fmod(along + s.params.w, s.params.z * 2.0);
            a *= smoothstep(s.params.z + aa, s.params.z - aa, m);
        }
        // Fade along the segment: b.x = start alpha, b.y = end alpha.
        float t = clamp(along / max(len, 0.001), 0.0, 1.0);
        a *= mix(s.b.x, s.b.y, t);
    } else if (kind == 1) {
        // Soft band between radii (habitable zone). a.z = inner, a.w = outer, params.y = edge line width.
        float d = length(in.local);
        float inner = s.a.z, outer = s.a.w;
        float band = smoothstep(inner - aa, inner + aa, d) * smoothstep(outer + aa, outer - aa, d);
        float edges = smoothstep(s.params.y + aa, 0.0, abs(d - inner)) + smoothstep(s.params.y + aa, 0.0, abs(d - outer));
        a = band * s.params.z + clamp(edges, 0.0, 1.0) * 0.7;
    } else if (kind == 2) {
        // Soft glowing particle. a.z = radius.
        float d = length(in.local) / max(s.a.z, 0.001);
        a = exp(-d * d * 1.6);
        additive = s.params.y > 0.5;
    } else if (kind == 3) {
        // Shockwave ring. a.z = radius, a.w = thickness.
        float d = length(in.local);
        float k = (d - s.a.z) / max(s.a.w, 0.5);
        a = exp(-k * k * 2.0);
        additive = true;
    } else if (kind == 4) {
        // Planetary ring / accretion disk. a.z inner, a.w outer, params.y tilt, z body radius, w half (0 back, 1 front).
        float tilt = s.params.y;
        float2 q = float2(in.local.x, in.local.y / tilt);
        float d = length(q);
        float inner = s.a.z, outer = s.a.w;
        float t = (d - inner) / max(outer - inner, 0.001);
        if (t < 0.0 || t > 1.0) discard_fragment();
        bool front = in.local.y > 0.0;
        if ((s.params.w > 0.5) != front) discard_fragment();
        // Occluded by the planet's disk on the back half.
        if (!front && length(in.local) < s.params.z) discard_fragment();
        float seed = s.b.x;
        float bands = 0.55 + 0.45 * sin(t * 60.0 + seed) * sin(t * 23.0 + seed * 2.0);
        float gaps = smoothstep(0.0, 0.02, abs(t - 0.62)) ;   // Cassini-like division
        float edge = smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.92, t);
        a = bands * gaps * edge * s.color.a;
        additive = s.b.y > 0.5;   // accretion disks glow
        if (additive) {
            float swirl = 0.7 + 0.3 * sin(atan2(q.y, q.x) * 3.0 - u.time * 2.0 + t * 20.0);
            float heat = 1.0 - t;
            float3 c = mix(s.color.rgb, float3(1.0, 0.95, 0.85), heat * heat);
            return float4(c * a * swirl * (0.6 + heat), 0.0);
        }
        return float4(s.color.rgb * a, a);
    } else if (kind == 5) {
        // Tapered additive beam (laser, polar jet, comet tail). params.y start width, z end width, w flicker.
        float len = length(s.a.zw - s.a.xy);
        float t = clamp(in.local.x / max(len, 0.001), 0.0, 1.0);
        float w = mix(s.params.y, s.params.z, t) * 0.5;
        float core = exp(-pow(in.local.y / max(w * 0.35, 0.3), 2.0));
        float halo = exp(-pow(in.local.y / max(w, 0.5), 2.0)) * 0.5;
        float fade = mix(s.b.x, s.b.y, t);
        float flicker = 1.0 - s.params.w * 0.25 * (0.5 + 0.5 * sin(u.time * 40.0 + in.local.x * 0.2));
        if (in.local.x < 0.0 || in.local.x > len) fade *= 0.0;
        float3 c = s.color.rgb * halo + mix(s.color.rgb, float3(1.0), 0.6) * core;
        return float4(c * fade * flicker * s.color.a, 0.0);
    }

    a *= s.color.a;
    if (additive) return float4(s.color.rgb * a, 0.0);
    return float4(s.color.rgb * a, a);
}
