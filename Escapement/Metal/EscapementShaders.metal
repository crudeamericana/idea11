#include <metal_stdlib>
using namespace metal;

struct ScopeVertexOut {
    float4 position [[position]];
    float2 uv;
};

struct ScopeUniforms {
    float4 baseColor;
    float4 accentColor;
    float energy;
    float zeta;
    float isDark;
    float padding;
};

vertex ScopeVertexOut scope_vertex(uint vid [[vertex_id]]) {
    const float2 positions[3] = {
        float2(-1.0, -1.0),
        float2(3.0, -1.0),
        float2(-1.0, 3.0)
    };
    ScopeVertexOut out;
    out.position = float4(positions[vid], 0.0, 1.0);
    out.uv = 0.5 * (positions[vid] + 1.0);
    return out;
}

fragment float4 scope_backdrop_fragment(
    ScopeVertexOut in [[stage_in]],
    constant ScopeUniforms &u [[buffer(0)]]
) {
    float2 centered = in.uv - float2(0.5, 0.5);
    float dist = length(centered * float2(1.15, 1.0));

    // Subtle precision drafting vignette + harmonic energy field
    float vignette = smoothstep(0.95, 0.22, dist);
    float edgeDarken = u.isDark > 0.5 ? (1.0 - (1.0 - vignette) * 0.26) : (1.0 - (1.0 - vignette) * 0.035);

    float energyGlow = exp(-dist * dist * (5.2 + u.zeta * 2.4)) * clamp(u.energy, 0.0, 1.0);
    float glowScale = u.isDark > 0.5 ? 0.095 : 0.032;

    float3 col = u.baseColor.rgb * edgeDarken;
    col = mix(col, u.accentColor.rgb, energyGlow * glowScale);
    return float4(col, 1.0);
}
