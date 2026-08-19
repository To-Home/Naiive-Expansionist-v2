shader_type spatial;

uniform sampler2D screen_texture : hint_screen_texture;
render_mode unshaded, fog_disabled, ambient_light_disabled, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;
stencil_mode read, 1, compare_equal;

uniform float opacity : hint_range(0.0, 1.0) = 0.3;
uniform float noise_scale : hint_range(0.1, 500.0, 0.1) = 100.0;



void vertex() {
	POSITION = vec4(VERTEX, 1.0);
	// Called for every vertex the material is visible on.
}
uniform float noise_amount : hint_range(0.0, 1.0) = 0.15;

float random(vec2 uv) {
	return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float noise = random(UV * noise_scale);

	ALBEDO = vec3(noise) * noise_amount;
	ALPHA = opacity;
	
	//vec4 random = clamp(original_color, 0.0, 1.0);
	
	//vec3 screen_rgb = texture(screen_texture, SCREEN_UV).rgb;
	//screen_rgb.r += 0.1;
	//ALBEDO = screen_rgb;
	// Called for every pixel the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
