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

    // Ondulation douce de la surface en bas de l'écran
    float wave = sin(uv.x * 16.0 + uTime * 2.5) * 0.025 + cos(uv.x * 8.0 - uTime * 1.8) * 0.015;
    float waterBody = smoothstep(0.60 + wave, 1.0, uv.y);

    // Reflets caustiques ondulants dans la masse d'eau
    float caustic = sin(uv.x * 28.0 + uTime * 3.0 + sin(uv.y * 15.0 - uTime * 2.0)) * 0.5 + 0.5;
    caustic = pow(caustic, 3.0) * waterBody;

    // Bulles ascendantes qui oscillent latéralement
    vec2 grid = vec2(uv.x * 20.0, uv.y * 14.0 + uTime * 1.9);
    vec2 id = floor(grid);
    vec2 f = fract(grid) - 0.5;
    float rnd = hash(id);

    float bubble = 0.0;
    if (rnd > 0.86) {
        vec2 sway = vec2(sin(uTime * 2.8 + rnd * 18.0) * 0.22, 0.0);
        float dist = length(f - sway);
        // Anneau lumineux de bulle plutôt qu'un point plein
        float ring = smoothstep(0.20, 0.14, dist) - smoothstep(0.14, 0.06, dist);
        bubble = clamp(ring * 1.5, 0.0, 1.0) * smoothstep(0.25, 0.95, uv.y);
    }

    vec3 deepWater = vec3(0.04, 0.22, 0.42);
    vec3 aquaGlow = vec3(0.25, 0.78, 0.95);
    vec3 waterColor = mix(deepWater, aquaGlow, caustic * 0.55 + bubble * 0.85);

    float alpha = clamp(waterBody * 0.50 + caustic * 0.20 + bubble * 0.80, 0.0, 0.85);

    fragColor = vec4(waterColor * alpha, alpha);
}