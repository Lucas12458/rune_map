#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;

out vec4 fragColor;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
    vec2 uv = FlutterFragCoord().xy / uSize;

    // Halo chaud concentré en bas de l'écran qui ondule
    float flicker = sin(uv.x * 18.0 + uTime * 5.0) * 0.03 + cos(uv.x * 9.0 - uTime * 3.5) * 0.02;
    float baseHeat = smoothstep(0.55 + flicker, 1.0, uv.y);

    // Particules de braises qui montent
    vec2 grid = vec2(uv.x * 22.0, uv.y * 14.0 + uTime * 2.8);
    vec2 id = floor(grid);
    vec2 f = fract(grid) - 0.5;
    float rnd = hash(id);

    float ember = 0.0;
    if (rnd > 0.86) {
        vec2 offset = vec2(sin(uTime * 3.0 + rnd * 20.0) * 0.25, 0.0);
        float dist = length(f - offset);
        ember = smoothstep(0.18, 0.02, dist) * smoothstep(0.2, 0.95, uv.y);
    }

    vec3 fireColor = mix(vec3(0.9, 0.2, 0.02), vec3(1.0, 0.65, 0.1), ember + baseHeat * 0.4);
    float alpha = clamp(baseHeat * 0.45 + ember * 0.85, 0.0, 0.85);

    fragColor = vec4(fireColor * alpha, alpha);
}