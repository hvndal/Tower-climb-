#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Colors arrive premultiplied by alpha.

constant float3 factumLumaWeights = float3(0.2126, 0.7152, 0.0722);

// The same constants as `FilmGrade` in FactumDesign; keep them in step.
static float3 factumGrade(float3 rgb) {
    float luma = dot(rgb, factumLumaWeights);
    float3 c = float3(luma) + (rgb - float3(luma)) * 0.78;
    c = (c - 0.45) * 1.08 + 0.45;
    float shadow = 1.0 - smoothstep(0.0, 0.6, luma);
    c += float3(-0.030, 0.020, 0.035) * shadow;
    float3 held = 0.72 + (c - 0.72) * 0.72;
    c = select(c, held, c > float3(0.72));
    return saturate(c);
}

[[ stitchable ]] half4 factumFilmGrade(float2 position, half4 color) {
    if (color.a <= 0.0h) { return color; }
    float3 rgb = float3(color.rgb) / float(color.a);
    return half4(half3(factumGrade(rgb)) * color.a, color.a);
}

static float factumHash(float2 p) {
    float3 q = fract(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// Very fine grain that changes 12 times a second.
[[ stitchable ]] half4 factumGrain(float2 position, half4 color, float time, float intensity) {
    float frame = floor(time * 12.0);
    float2 cell = floor(position * 1.5) + float2(fmod(frame * 37.0, 289.0), fmod(frame * 17.0, 283.0));
    float noise = factumHash(cell) - 0.5;
    half3 rgb = color.rgb + half(noise * intensity) * color.a;
    return half4(clamp(rgb, half3(0.0h), half3(color.a)), color.a);
}

// Reveal light: dawn on stone. A soft diagonal front; highlights catch first, then midtones,
// then shadows. progress 0 is nearly black, 1 is the untouched picture.
[[ stitchable ]] half4 factumReveal(float2 position, half4 color, float4 bounds, float progress) {
    if (color.a <= 0.0h) { return color; }
    float2 uv = (position - bounds.xy) / max(bounds.zw, float2(1.0));
    float3 rgb = float3(color.rgb) / float(color.a);
    float luma = dot(rgb, factumLumaWeights);
    float diagonal = saturate(uv.x * 0.6 + uv.y * 0.4);
    float order = (1.0 - saturate(luma * 1.25)) * 0.45 + diagonal * 0.35;
    float lit = smoothstep(order, order + 0.2, saturate(progress));
    float3 night = rgb * 0.05 + float3(0.004, 0.012, 0.018);
    float front = lit * (1.0 - lit) * 4.0;
    float3 warm = float3(0.11, 0.065, 0.01) * front * luma;
    float3 out = saturate(mix(night, rgb, lit) + warm);
    return half4(half3(out) * color.a, color.a);
}

// Directional blur along x, `blurLength` points long in total.
[[ stitchable ]] half4 factumSpeedBlur(float2 position, SwiftUI::Layer layer, float blurLength) {
    const int samples = 11;
    half4 total = half4(0.0h);
    half weight = 0.0h;
    for (int i = 0; i < samples; i++) {
        float t = float(i) / float(samples - 1) - 0.5;
        half4 sample = layer.sample(position + float2(t * blurLength, 0.0));
        if (sample.a <= 0.0h) { continue; }
        half w = half(1.0 - abs(t));
        total += sample * w;
        weight += w;
    }
    return weight > 0.0h ? total / weight : layer.sample(position);
}

// Bloom behind lines and rings: averages the alpha around each point and lays the tint under it.
[[ stitchable ]] half4 factumGlow(float2 position, SwiftUI::Layer layer, float radius, half4 tint) {
    half4 base = layer.sample(position);
    float halo = 0.0;
    float total = 0.0;
    for (int ring = 1; ring <= 3; ring++) {
        float reach = radius * float(ring) / 3.0;
        float weight = 1.0 - float(ring - 1) * 0.3;
        for (int tap = 0; tap < 10; tap++) {
            float angle = (float(tap) + 0.5 * float(ring)) * 6.2831853 / 10.0;
            float2 offset = float2(cos(angle), sin(angle)) * reach;
            halo += float(layer.sample(position + offset).a) * weight;
            total += weight;
        }
    }
    half strength = half(saturate(halo / total * 1.8) * 0.75);
    return base + tint * strength * (1.0h - base.a);
}
