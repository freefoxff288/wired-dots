#version 440
// Wired Live: зерно, строки развёртки, проплывающая полоса, мигание ярких деталей, глитч со сдвигом полос и расслоением цветов.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;     // секунды
    float glitch;   // 0..1, сила текущего глитча
    float seed;     // меняется на каждый глитч
    float flash;    // 0..1, мигание ярких деталей
    vec2 res;       // размер в пикселях
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void main() {
    vec2 uv = qt_TexCoord0;
    // глитч: часть горизонтальных полос сдвигается вбок
    float band = floor(uv.y * 28.0);
    float hit = step(0.75, hash(vec2(band, seed)));
    uv.x += glitch * hit * (hash(vec2(band, seed + 7.0)) - 0.5) * 0.09;
    // расслоение цветов (слегка всегда, сильно во время глитча)
    float ca = 0.0007 + glitch * 0.007;
    vec3 c = vec3(texture(source, uv + vec2(ca, 0.0)).r,
                  texture(source, uv).g,
                  texture(source, uv - vec2(ca, 0.0)).b);
    // яркие детали (цепи, провода, блики) иногда вспыхивают
    float lum = dot(c, vec3(0.299, 0.587, 0.114));
    c += c * pow(lum, 3.0) * flash * 1.6;
    // медленно проплывающая светлая полоса
    float roll = fract(time * 0.035);
    c += vec3(0.25, 0.4, 0.95) * 0.06 * smoothstep(0.06, 0.0, abs(uv.y - roll));
    // строки развёртки и зерно
    c *= 0.95 + 0.05 * sin(uv.y * res.y * 3.14159);
    c += (hash(floor(uv * res) + fract(time) * 91.0) - 0.5) * 0.04;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
