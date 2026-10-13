shader_type canvas_item;
// Цветокоррекция мира под стрик: насыщенность, контраст, «жжёность», аберрация.
// Висит на CanvasLayer над миром, но под HUD — интерфейс не трогает.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float saturation = 1.0;   // 0 = ч/б, 1 = как есть, >1 = кислотно
uniform float contrast = 1.0;
uniform float exposure = 1.0;     // >1 = пересвет (импульс при взятии уровня)
uniform float burn = 0.0;         // 0..1: S-кривая + тёплые тени
uniform vec4 burn_shadow_tint : source_color = vec4(0.55, 0.2, 0.04, 1.0);
uniform float aberration = 0.0;   // смещение каналов на краях, в пикселях

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;
	if (aberration > 0.0) {
		vec2 off = (uv - vec2(0.5)) * 2.0 * aberration * SCREEN_PIXEL_SIZE;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	col *= exposure;

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	col = clamp(col, 0.0, 1.0);

	// «Жжёность»: тени уходят в ржаво-оранжевый, кривая становится круче.
	float shadow = 1.0 - smoothstep(0.0, 0.45, luma);
	col += burn_shadow_tint.rgb * burn * shadow * 0.45;
	col = mix(col, smoothstep(0.0, 1.0, col), burn);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
