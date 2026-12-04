shader_type canvas_item;
// Menu and game background: deep navy, a faint perspective-free grid that drifts
// slowly, a soft glow in the middle and a vignette. Works in GL Compatibility.

uniform vec4 base_color : source_color = vec4(0.031, 0.039, 0.086, 1.0);
uniform vec4 grid_color : source_color = vec4(0.16, 0.18, 0.42, 1.0);
uniform vec4 glow_color : source_color = vec4(0.10, 0.12, 0.30, 1.0);
uniform float cell = 48.0;
uniform float speed = 6.0;
uniform float grid_strength = 0.22;

void fragment() {
	vec2 px = FRAGCOORD.xy + vec2(0.0, TIME * speed);
	vec2 g = abs(fract(px / cell) - 0.5) * cell;
	float line = 1.0 - smoothstep(0.0, 1.2, min(g.x, g.y));
	vec2 uv = SCREEN_UV - 0.5;
	float center = 1.0 - smoothstep(0.0, 0.75, length(uv * vec2(1.0, 1.4)));
	float vignette = smoothstep(0.95, 0.35, length(uv * vec2(1.1, 1.5)));
	vec3 col = base_color.rgb + glow_color.rgb * center * 0.6;
	col += grid_color.rgb * line * grid_strength * (0.35 + 0.65 * center);
	COLOR = vec4(col * (0.55 + 0.45 * vignette), 1.0);
}
