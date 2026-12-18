shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled;

uniform float intensity : hint_range(0.0, 0.85) = 0.0;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float dist = length(centered);
	float edge = smoothstep(0.55 - intensity * 0.35, 1.15, dist);
	ALBEDO = color.rgb;
	ALPHA = clamp(edge * intensity, 0.0, 0.85);
}
