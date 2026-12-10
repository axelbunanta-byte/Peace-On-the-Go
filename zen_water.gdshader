shader_type canvas_item;
render_mode unshaded;

uniform int scene_theme = 0;
uniform bool cascade_style = false;
uniform vec2 viewport_size = vec2(420.0, 780.0);
uniform float elapsed = 0.0;
uniform vec3 disturbances[8];

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), w.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), w.x), w.y);
}

float texture_field(vec2 p) {
	return 0.56 * noise(p) + 0.29 * noise(p * 2.03) + 0.15 * noise(p * 4.07);
}

vec3 desert_landscape(vec2 uv, vec2 p, float aspect, float t, float disturbance) {
	vec3 sky = mix(vec3(0.43, 0.58, 0.64), vec3(0.94, 0.75, 0.51), smoothstep(0.0, 0.48, uv.y));
	vec2 sun_offset = (uv - vec2(0.72, 0.22)) * vec2(1.0, aspect);
	float sun_distance = length(sun_offset);
	sky += exp(-sun_distance * 7.0) * vec3(0.23, 0.15, 0.06);
	sky = mix(sky, vec3(1.0, 0.91, 0.67), 1.0 - smoothstep(0.066, 0.070, sun_distance));
	vec3 color = sky;
	for (int i = 0; i < 5; i++) {
		float layer = float(i);
		float x = uv.x + layer * 0.32;
		float crest = 0.38 + layer * 0.12 + sin(x * 4.8) * 0.074 + sin(x * 8.2 + layer) * 0.018;
		float depth = uv.y - crest;
		float slope = 0.5 + 0.5 * cos(x * 4.8);
		vec3 lit = mix(vec3(0.72, 0.46, 0.29), vec3(0.86, 0.53, 0.26), layer / 4.0);
		vec3 shade = vec3(0.41, 0.23, 0.16);
		float light = clamp(0.28 + 0.69 * slope + 0.54 * smoothstep(0.01, 0.22, depth), 0.0, 1.0);
		vec3 sand = mix(shade, lit, light);
		float grain = noise(p * 410.0) - 0.5;
		float ridges = sin(depth * (117.0 + 41.0 * layer) + x * 5.0 + noise(p * 15.0) * 2.7);
		float wind = texture_field(p * vec2(4.0, 48.0) - vec2(t * 0.32, t * 0.03));
		sand += grain * 0.11 + ridges * 0.022 + smoothstep(0.62, 0.87, wind) * 0.10;
		sand += max(0.0, disturbance) * vec3(0.21, 0.15, 0.09) * (0.4 + 0.6 * wind);
		sand += exp(-abs(depth) * 102.0) * vec3(0.11, 0.068, 0.035);
		color = mix(color, sand, smoothstep(-0.002, 0.002, depth));
	}
	return color;
}

void fragment() {
	vec2 uv = UV;
	vec2 scale = viewport_size / viewport_size.x;
	vec2 p = uv * scale;
	float t = elapsed;
	if (cascade_style) {
		t *= 1.65;
	}
	float ripple = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 touch = disturbances[i];
		vec2 offset = (uv - touch.xy) * scale * vec2(1.0, 1.55);
		float radius = length(offset);
		float front = radius - touch.z * 0.23;
		float envelope = exp(-240.0 * front * front) * exp(-1.30 * touch.z);
		ripple += sin(front * 157.0) * envelope * smoothstep(0.008, 0.04, radius);
	}
	float drift = texture_field(p * vec2(5.0, 17.0) + vec2(t * 0.12, -t * 0.18));
	float wave = texture_field(p * vec2(11.0, 48.0) + vec2(t * 0.24, drift * 1.6 - t * 0.41));
	float glint = smoothstep(0.66, 0.88, wave + ripple * 0.14);
	vec3 color;
	if (scene_theme == 2) {
		color = desert_landscape(uv, p, scale.y, t, ripple);
	} else if (scene_theme == 1) {
		float swell = 0.023 * sin(t * 0.69) + 0.009 * sin(t * 1.37 + uv.x * 7.0);
		float shoreline = 0.70 + 0.085 * sin(uv.x * 3.1 - 0.8) + swell;
		if (cascade_style) {
			shoreline -= (uv.x - 0.5) * 0.35;
		}
		float depth = uv.y - shoreline + (drift - 0.5) * 0.019 + ripple * 0.004;
		float sand_grain = noise(p * 330.0) - 0.5;
		vec3 sand = mix(vec3(0.46, 0.33, 0.22), vec3(0.76, 0.62, 0.43), smoothstep(0.0, 0.12, depth));
		sand += sand_grain * 0.11 + (texture_field(p * 20.0) - 0.5) * 0.09;
		vec3 sea = mix(vec3(0.045, 0.22, 0.29), vec3(0.18, 0.52, 0.48), smoothstep(0.0, 0.75, uv.y));
		sea += (wave - 0.5) * vec3(0.19, 0.25, 0.22);
		sea += glint * vec3(0.33, 0.34, 0.26);
		sea += ripple * vec3(0.10, 0.19, 0.18);
		float bubbles = texture_field(vec2(p.x * 96.0, (depth + t * 0.003) * 138.0));
		float foam = exp(-abs(depth) * 138.0) * (0.3 + 0.7 * smoothstep(0.25, 0.76, bubbles));
		float wash = exp(-abs(depth + 0.037 + swell * 0.42) * 82.0) * smoothstep(0.43, 0.8, bubbles);
		color = mix(sea, sand, smoothstep(-0.011, 0.012, depth));
		color = mix(color, vec3(0.82, 0.90, 0.81), clamp(foam + 0.42 * wash, 0.0, 1.0));
	} else {
		float canopy = texture_field(vec2(p.x * 4.1 + (wave - 0.5) * 0.38, p.y * 3.9 + ripple * 0.032));
		float reflection = smoothstep(0.30, 0.70, canopy);
		color = mix(vec3(0.034, 0.12, 0.13), vec3(0.18, 0.32, 0.25), reflection);
		float sky_offset = uv.x - 0.64 + (drift - 0.5) * 0.22;
		float sky = exp(-9.0 * sky_offset * sky_offset);
		color = mix(color, vec3(0.29, 0.44, 0.46), sky * smoothstep(0.47, 0.84, canopy) * 0.8);
		color += (wave - 0.5) * vec3(0.14, 0.23, 0.24);
		color += glint * vec3(0.28, 0.37, 0.34);
		color += ripple * vec3(0.15, 0.24, 0.23);
	}
	if (cascade_style) {
		float current = texture_field(vec2(p.x * 31.0 + p.y * 8.0, p.y * 7.0 - t * 0.86));
		float streak = smoothstep(0.69, 0.91, current);
		vec3 streak_color = scene_theme == 2 ? vec3(0.28, 0.16, 0.07) : vec3(0.16, 0.27, 0.28);
		float mask = scene_theme == 2 ? smoothstep(0.37, 0.67, uv.y) : 1.0;
		float edge = smoothstep(0.0, 0.18, uv.x) * smoothstep(0.0, 0.18, 1.0 - uv.x);
		color = color * (0.66 + edge * 0.10) + streak * streak_color * mask;
	}
	COLOR = vec4(color, 1.0);
}
