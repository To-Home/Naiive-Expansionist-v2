shader_type spatial;
render_mode blend_mix;

uniform float noise_amount : hint_range(0.0, 1.0) = 0.15;
uniform float opacity : hint_range(0.0, 1.0) = 0.3;
uniform float noise_scale : hint_range(0.1, 500.0, 0.1) = 100.0;
uniform sampler2D albedo_texture : source_color;

float random(vec2 uv) {
	return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 base = texture(albedo_texture, UV);
	float noise = random(UV * noise_scale);

	ALBEDO = base.rgb + vec3(noise - 0.5) * noise_amount;
	ALPHA = base.a * opacity;
}