#include <metal_stdlib>
using namespace metal;

// Light moves across a fixed field of points, so the texture travels with the
// shell instead of flickering or changing its silhouette.
[[stitchable]] half4 pebbleSurface(
    float2 position,
    half4 color,
    float4 bounds,
    float diameter,
    float phase,
    float strength,
    float lift
) {
    const float2 point = (position - (bounds.xy + bounds.zw * 0.5f)) / diameter;
    const float radius = length(point / float2(0.47f, 0.39f));
    if (radius >= 0.97f || color.a <= half(0.01f)) {
        return color;
    }

    const float drift = sin(phase);
    const float2 center = float2(0.27f + 0.026f * drift, -0.12f + lift + 0.046f * drift);
    const float2 offset = point - center;
    const float2 beam = float2(offset.x + 0.25f * offset.y, offset.y) / float2(0.10f, 0.15f);
    const float sheen = exp(-dot(beam, beam));

    const float2 grid = point * 29.0f;
    const float2 cell = floor(grid);
    const float variation = fract(dot(cell, float2(0.618034f, 0.414214f)));
    const float points = (1.0f - smoothstep(0.08f, 0.22f, length(fract(grid) - 0.5f)))
        * smoothstep(0.32f, 0.88f, variation);

    const float interior = 1.0f - smoothstep(0.74f, 0.97f, radius);
    const float face = smoothstep(0.15f, 0.22f, point.x);
    const half amount = half(strength * interior * face * sheen * (0.18f + 0.70f * points));
    const half3 cyan = half3(0.42h, 0.92h, 0.99h) * color.a;
    return half4(mix(color.rgb, cyan, half3(amount)), color.a);
}

// SwiftUI asks for the source pixel at each output position. Remap each row
// independently so the crown can lead while the base of the glass catches up.
[[stitchable]] float2 pebbleMorph(
    float2 position,
    float4 bounds,
    float diameter,
    float tension,
    float lean
) {
    const float2 center = bounds.xy + bounds.zw * 0.5f;
    const float2 point = (position - center) / diameter;
    const float rise = max(tension, 0.0f);
    const float tuck = max(-tension, 0.0f);
    const float height = 1.0f + 0.14f * rise - 0.035f * tuck;
    const float sourceY = point.y / height;

    const float crown = clamp(-sourceY / 0.42f, 0.0f, 1.0f);
    const float base = clamp(sourceY / 0.42f, 0.0f, 1.0f);
    const float belt = exp(-26.0f * sourceY * sourceY);
    const float spread = 1.0f - 0.075f * rise
        + 0.10f * rise * base
        - (0.13f - 0.055f * belt) * tuck;
    const float drift = lean * (0.13f * crown * crown - 0.025f * base * base);

    const float sourceX = (point.x - drift) / spread;
    return center + float2(sourceX, sourceY) * diameter;
}
