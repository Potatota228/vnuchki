shader_type canvas_item;
// Красная виньетка по краям экрана. intensity задаёт HUD по уровню стрика.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.75, 0.0, 0.04, 1.0);
uniform float inner_radius : hint_range(0.0, 1.5) = 0.45;
uniform float outer_radius : hint_range(0.0, 1.5) = 1.05;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed = 6.0;

void fragment() {
	float d = length(UV - vec2(0.5)) * 1.4142;
	float v = smoothstep(inner_radius, outer_radius, d);
	float pulse = 1.0 - pulse_amount * (0.5 + 0.5 * sin(TIME * pulse_speed));
	COLOR = vec4(tint.rgb, tint.a * v * intensity * pulse);
}
