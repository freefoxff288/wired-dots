#version 440
// Свечение текста и прозрачный фон терминала: всё, что отличается от цвета фона, — «чернила».
// Фон становится полупрозрачным (bgAlpha), вокруг чернил — мягкий ореол (glow).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 bgc;
    float bgAlpha;
    float glow;
    vec2 px;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    float ink = clamp(length(c.rgb - bgc.rgb) * 3.0, 0.0, 1.0);
    vec3 halo = vec3(0.0);
    if (glow > 0.0) {
        // 4×4 выборки между пикселями: линейная фильтрация усредняет по 4 текселя за раз (радиус ~8px, 16 выборок)
        float wsum = 0.0;
        for (int i = 0; i < 4; i++)
            for (int j = 0; j < 4; j++) {
                vec2 o = vec2(float(i) * 4.0 - 6.0, float(j) * 4.0 - 6.0);
                float w = exp(-dot(o, o) / 50.0);
                vec3 s = texture(source, qt_TexCoord0 + o * px).rgb;
                halo += max(s - bgc.rgb, 0.0) * w;
                wsum += w;
            }
        halo = halo / wsum * glow * 1.4;   // мягче: шире и вдвое слабее
    }
    float a = max(mix(bgAlpha, 1.0, ink), min(1.0, bgAlpha + length(halo)));
    vec3 col = mix(bgc.rgb, c.rgb, ink) + halo;   // ореол добавляется поверх
    fragColor = vec4(col * a, a) * qt_Opacity;      // premultiplied
}
