shader_type canvas_item;
// Постобработка мира: цветокоррекция под стрик + дизеринг.
// Висит на CanvasLayer над миром, но под HUD — интерфейс не трогает.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

// --- Цвет -------------------------------------------------------------------
uniform float saturation = 1.0;   // 0 = ч/б, 1 = как есть, >1 = кислотно
uniform float contrast = 1.0;
uniform float exposure = 1.0;     // >1 = пересвет (импульс при взятии уровня)
// Раздельное тонирование: тени → shadow_tint, светлое → highlight_tint. 0.5 серого = нейтрально.
uniform vec4 shadow_tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 highlight_tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float split_tone = 0.0;   // 0..1 сила тонирования
uniform float crunch = 0.0;       // 0..1 S-кривая (жёсткость)
uniform float grain = 0.0;        // зерно; с дизерингом лучше 0 — мерцает
uniform float aberration = 0.0;   // смещение каналов на краях, в пикселях

// --- Дизеринг -------------------------------------------------------------
uniform bool dither_enabled = true;
uniform float pixel_size = 2.0;           // размер «большого пикселя»
uniform float color_levels = 5.0;         // уровней на канал
uniform int bayer_size : hint_range(2, 8) = 2;  // 2, 4 или 8
uniform float dither_strength = 1.0;      // 0 = ступеньки, 1 = полный дизеринг
// Положение камеры в пикселях: сетка дизеринга привязана к миру, а не к экрану,
// поэтому при движении камеры узор не «плывёт».
uniform vec2 world_offset = vec2(0.0);

float bayer2(vec2 a) {
	a = floor(a);
	return fract(dot(a, vec2(0.5, a.y * 0.75)));
}
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
float bayer8(vec2 a) { return bayer4(0.5 * a) * 0.25 + bayer2(a); }

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 cell = FRAGCOORD.xy;
	if (dither_enabled) {
		vec2 world_px = FRAGCOORD.xy + world_offset;
		cell = floor(world_px / pixel_size);
		vec2 center_px = (cell + 0.5) * pixel_size - world_offset;
		uv = center_px * SCREEN_PIXEL_SIZE;
	}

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

	vec3 tone = mix(shadow_tint.rgb, highlight_tint.rgb, smoothstep(0.05, 0.75, luma));
	col = mix(col, clamp(col * tone * 2.0, 0.0, 1.0), split_tone);

	col = mix(col, smoothstep(0.0, 1.0, col), crunch);

	if (grain > 0.0) {
		col += (hash(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 24.0)) - 0.5) * grain;
	}

	if (dither_enabled) {
		float t = bayer_size <= 2 ? bayer2(cell) : (bayer_size <= 4 ? bayer4(cell) : bayer8(cell));
		t = mix(0.5, t, dither_strength);
		float steps = max(color_levels - 1.0, 1.0);
		col = floor(clamp(col, 0.0, 1.0) * steps + t) / steps;
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
