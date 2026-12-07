#include <metal_stdlib>
using namespace metal;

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
