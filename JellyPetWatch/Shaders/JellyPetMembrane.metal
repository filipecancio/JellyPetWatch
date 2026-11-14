#include <TargetConditionals.h>
#if !TARGET_OS_WATCH && __METAL_VERSION__

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// MARK: - Referência Metal [[ stitchable ]] (Paridade 1:1 com membrana-ios)
// Nota: No watchOS, SwiftUI_Metal.h desabilita SwiftUI::Layer (#if !TARGET_OS_WATCH),
// portanto o Apple Watch executa este mesmo pipeline SDF + smin + Liquid Glass via SKShader (Metal GPU).

static inline float sdRoundBox(float2 p, float2 b, float r) {
    float2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0f) + length(max(q, 0.0f)) - r;
}

static inline float sdCircle(float2 p, float r) {
    return length(p) - r;
}

static inline float2 smin(float a, float b, float k) {
    float safeK = max(k, 0.001f);
    float h = max(safeK - abs(a - b), 0.0f) / safeK;
    float m = h * h * 0.5f;
    float s = m * safeK * 0.5f;
    if (a < b) {
        return float2(a - s, m);
    } else {
        return float2(b - s, 1.0f - m);
    }
}

#endif

