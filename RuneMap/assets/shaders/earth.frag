#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;

out vec4 fragColor;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void main() {
    vec2 uv = FlutterFragCoord().xy / uSize;

    // Sol brumeux sombre et minéral en bas
    float ridge = sin(uv.x * 12.0 + 1.2) * 0.02 + cos(uv.x * 25.0) * 0.01;
    float groundFog = smoothstep(0.68 + ridge, 1.0, uv.y);

    // Spores flottantes lentes
    vec2 grid = vec2(uv.x * 16.0 + sin(uTime * 0.5) * 0.5, uv.y * 12.0 - uTime * 0.4);
    vec2 id = floor(grid);
    vec2 f = fract(grid) - 0.5;
    float rnd = hash(id);

    float spore = 0.0;
    if (rnd > 0.88) {
        float pulse = 0.6 + 0.4 * sin(uTime * 2.5 + rnd * 15.0);
        spore = smoothstep(0.16, 0.01, length(f)) * pulse;
    }

    vec3 earthColor = mix(vec3(0.18, 0.28, 0.12), vec3(0.55, 0.85, 0.35), spore);
    float alpha = clamp(groundFog * 0.55 + spore * 0.7, 0.0, 0.8);

    fragColor = vec4(earthColor * alpha, alpha);
}