/*
Wave adapted from https://github.com/WillSuo-Github/Siri27SiriAnimation (d56f694)

MIT License

Copyright (c) 2026 Will Suo

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*/

#include <metal_stdlib>
using namespace metal;

struct SiriUniforms {
    float2 iResolution;
    float iTime;
    float level;
};

struct VertexOut {
    float4 position [[position]];
};

vertex VertexOut siriFullscreenVertex(uint vertexID [[vertex_id]]) {
    VertexOut out;
    float2 position = vertexID == 0 ? float2(-1.0, -1.0)
        : vertexID == 1 ? float2(3.0, -1.0)
        : float2(-1.0, 3.0);
    out.position = float4(position, 0.0, 1.0);
    return out;
}

constant float W_PI = 3.14159265359;
constant float W_AMPLITUDE = 0.32;
constant float W_FREQ = 1.1;
constant float W_ABER_FREQ = 1.0;
constant float W_SPEED = 2.4;
constant float W_ABERRATION = 2.6;
constant float W_THICKNESS = 3.0;
constant float W_INTENSITY = 2.0;
constant float W_FALLOFF = 1.7;
constant float W_EDGE_MASK = 0.4;
constant float W_EDGE_INSET = 0.0;
constant float W_BAND_FILL = 23800.0;
constant float W_BAND_THICK = 0.08;
constant float W_SOFTNESS = 2.5;
constant float W_LOW_AMP = 6.0;
constant float W_LOW_INT = 1.5;
constant float W_MID_ABER = 0.8;
constant float W_MID_ABAMP = 0.05;
constant float W_MID_SOFT = 0.4;
constant float W_HIGH_ABER = 0.5;
constant float W_HIGH_ABAMP = 0.06;

float3 waveSpectral4(int s) {
    float x = float(s);
    return clamp(
        float3(abs(x - 3.0) - 1.0, 2.0 - abs(x - 2.0), 2.0 - abs(x - 4.0)),
        float3(0.0),
        float3(1.0)
    );
}

float4 waveMain(float2 fragCoord, float2 resolution, float time, float level) {
    // Normalize the envelope separately so the wave reaches both capsule ends.
    float2 uv = fragCoord * 2.0 / resolution - 1.0;
    float2 p = uv * float2(6.6, 0.62);
    float yScreen = uv.y;
    float xN = uv.x * 0.9;
    float t = time;
    float low = level;
    float mid = level * (0.7 + 0.3 * sin(t * 1.7 + 2.0));
    float high = level * (0.6 + 0.4 * sin(t * 2.9 + 4.0));

    float drift = fmod(t, 20.0 * W_PI) * W_SPEED;

    float env = cos(W_PI * 0.5 * min(abs(0.9 * xN), 1.0));
    env *= env;

    float a1 = mix(0.016, W_AMPLITUDE, level) + 0.01 * low * W_LOW_AMP;
    float a2 = a1 + mid * W_MID_ABAMP + high * W_HIGH_ABAMP;
    float ab = W_ABERRATION + mid * W_MID_ABER + high * W_HIGH_ABER;
    float th = 0.01 * W_THICKNESS;
    float inten = 0.01 * (W_INTENSITY + low * W_LOW_INT);
    float soft = 0.01 * (W_SOFTNESS + mid * W_MID_SOFT);
    float yMain = a1 * env * sin(p.x * W_FREQ + drift);

    float bandFillTh = max(W_BAND_THICK, 1e-4);
    float bandAmt = 1e-4 * W_BAND_FILL * inten;
    float3 num = float3(0.0);
    float3 den = float3(0.0);

    for (int s = 0; s < 4; s++) {
        float3 hue = waveSpectral4(s);
        den += hue;
        float chroma = mix(-ab, ab, float(s) / 3.0);
        float yL = a2 * env * sin(p.x * W_ABER_FREQ + drift + chroma);
        float d = abs(p.y - yL);
        float line = inten / (sqrt(d * d + soft * soft) + th);
        float lo = min(yMain, yL);
        float hi = max(yMain, yL);
        float dBand = max(0.0, max(p.y - hi, lo - p.y));
        float band = bandAmt / (dBand + bandFillTh);
        num += hue * (line + band);
    }

    float3 col = num / den;

    float dM = abs(p.y - yMain);
    col += 0.5 * inten / (sqrt(dM * dM + soft * soft) + th);

    col = pow(max(col, float3(0.0)), float3(1.5));
    float emT = clamp((abs(yScreen) - 1.0 + W_EDGE_INSET) / (-max(W_EDGE_MASK, 1e-4)), 0.0, 1.0);
    float em = emT * emT * (3.0 - 2.0 * emT);
    float gauss = exp(-xN * xN * W_FALLOFF * W_FALLOFF);
    col *= em * gauss;

    col = saturate(col) * (1.0 - smoothstep(0.82, 1.0, abs(uv.x)));
    return float4(col, max(col.r, max(col.g, col.b)));
}

fragment float4 siriWaveFragment(VertexOut in [[stage_in]],
                                 constant SiriUniforms &uniforms [[buffer(0)]]) {
    float2 fragCoord = float2(in.position.x, uniforms.iResolution.y - in.position.y);
    return waveMain(fragCoord, uniforms.iResolution, uniforms.iTime, uniforms.level);
}

// MARK: - Prism Optical Ribbon Shader

struct PrismUniforms {
    float2 iResolution;
    float iTime;
    float level;
    float lightMode;
    float processing;
};

fragment float4 prismWaveFragment(VertexOut in [[stage_in]],
                                  constant PrismUniforms &u [[buffer(0)]]) {
    float2 uv = float2(in.position.x, u.iResolution.y - in.position.y) / max(u.iResolution, float2(1.0));
    // Centered coordinates: x in [-1, 1], y in [-1, 1]
    float2 p = uv * 2.0 - 1.0;

    // Smooth horizontal Gaussian + cosine window so ribbons taper invisibly at capsule ends.
    float edgeMask = 1.0 - smoothstep(0.76, 0.98, abs(p.x));
    float env = cos(W_PI * 0.5 * clamp(abs(p.x) * 1.02, 0.0, 1.0));
    env = env * env;

    float t = u.iTime;
    float lvl = clamp(u.level, 0.0, 1.0);
    float proc = clamp(u.processing, 0.0, 1.0);

    // Three optical caustic ribbons with distinct harmonic wavelengths and drift speeds.
    float ampBase = mix(0.18, 0.54, lvl) * (1.0 - proc * 0.55);

    float y1 = ampBase * env * (sin(p.x * 3.1 + t * 2.6) * 0.72 + sin(p.x * 5.8 - t * 1.9) * 0.28);
    float y2 = ampBase * 0.88 * env * (sin(p.x * 2.6 - t * 2.1 + 1.8) * 0.75 + cos(p.x * 4.9 + t * 1.5) * 0.25);
    float y3 = ampBase * 0.72 * env * (sin(p.x * 3.8 + t * 3.1 + 3.6) * 0.65 + sin(p.x * 6.4 - t * 2.3) * 0.35);

    // Crisp luminous core + soft optical bloom per ribbon.
    float d1 = abs(p.y - y1);
    float d2 = abs(p.y - y2);
    float d3 = abs(p.y - y3);

    float coreWidth = mix(0.036, 0.052, lvl);
    float bloomWidth = mix(0.16, 0.28, lvl);

    float c1 = exp(-(d1 * d1) / (coreWidth * coreWidth));
    float c2 = exp(-(d2 * d2) / (coreWidth * coreWidth));
    float c3 = exp(-(d3 * d3) / (coreWidth * coreWidth));

    float b1 = exp(-(d1 * d1) / (bloomWidth * bloomWidth)) * 0.42;
    float b2 = exp(-(d2 * d2) / (bloomWidth * bloomWidth)) * 0.38;
    float b3 = exp(-(d3 * d3) / (bloomWidth * bloomWidth)) * 0.34;

    // Subtle jewel palette for light mode, luminous cyan-iris-pearl palette for dark/glass mode.
    float3 col1 = mix(float3(0.30, 0.90, 1.00), float3(0.04, 0.56, 0.96), u.lightMode);
    float3 col2 = mix(float3(0.66, 0.52, 1.00), float3(0.45, 0.28, 0.92), u.lightMode);
    float3 col3 = mix(float3(1.00, 0.56, 0.86), float3(0.88, 0.24, 0.62), u.lightMode);

    float3 rgb = col1 * (c1 + b1) + col2 * (c2 + b2) + col3 * (c3 + b3);

    // Pearl specular highlight where ribbons cross each other.
    float overlap = (c1 * c2) + (c2 * c3) + (c1 * c3);
    float3 pearl = mix(float3(0.95, 0.98, 1.00), float3(0.24, 0.28, 0.58), u.lightMode);
    rgb += pearl * overlap * mix(0.55, 0.35, u.lightMode);

    // Gentle center shimmer wave when processing transcription.
    if (proc > 0.01) {
        float scanX = sin(t * 2.4) * 0.68;
        float scan = exp(-pow((p.x - scanX) / 0.28, 2.0)) * exp(-pow(p.y / 0.14, 2.0));
        rgb += mix(float3(0.80, 0.94, 1.0), float3(0.25, 0.45, 0.95), u.lightMode) * scan * proc * 0.9;
    }

    // Vertical soft vignette so bloom never clips against the top/bottom capsule edge.
    float vMask = 1.0 - smoothstep(0.65, 1.0, abs(p.y));
    rgb *= edgeMask * vMask;

    float alpha = clamp(max(rgb.r, max(rgb.g, rgb.b)) * mix(1.05, 1.15, u.lightMode), 0.0, 1.0);
    return float4(saturate(rgb), alpha);
}
