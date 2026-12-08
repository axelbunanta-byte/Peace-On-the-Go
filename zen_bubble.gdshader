shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec4 tint = COLOR;
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float edge = 1.0 - smoothstep(0.95, 1.0, radius);
	float rim = smoothstep(0.65, 0.97, radius);
	float highlight = exp(-14.0 * length(p - vec2(-0.34, -0.47)));
	float sheen = rim * (0.20 + 0.33 * smoothstep(-0.3, 0.9, -p.x - p.y));
	vec3 color = mix(tint.rgb, vec3(1.0, 0.97, 0.88), clamp(sheen + highlight, 0.0, 1.0));
	COLOR = vec4(color, edge * clamp(0.14 + rim * 0.44 + highlight, 0.0, 1.0));
}
