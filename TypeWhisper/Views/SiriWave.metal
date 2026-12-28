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
