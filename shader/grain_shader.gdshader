shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.05;
uniform float grain_size : hint_range(0.1, 10.0) = 1.0;
uniform float grain_density : hint_range(1.0, 160.0, 1.0) = 40.0;
uniform float seed = 43758.5453;

// Updated by color_rect.gd. These reconstruct the point on the horizontal
// world plane beneath each screen pixel for an orthographic Camera3D.
uniform vec3 camera_position;
uniform vec3 camera_right = vec3(1.0, 0.0, 0.0);
uniform vec3 camera_up = vec3(0.0, 1.0, 0.0);
uniform vec3 camera_basis_z = vec3(0.0, 0.0, 1.0);
uniform float camera_size = 1.0;
uniform float viewport_aspect = 1.0;
uniform float world_plane_y = 0.0;
uniform bool camera_keeps_width = false;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 original_color = textureLod(screen_texture, SCREEN_UV, 0.0);

	float view_width = camera_keeps_width ? camera_size : camera_size * viewport_aspect;
	float view_height = camera_keeps_width ? camera_size / viewport_aspect : camera_size;
	vec2 centered_uv = SCREEN_UV - vec2(0.5);
	vec3 ray_origin = camera_position
		+ camera_right * centered_uv.x * view_width
		- camera_up * centered_uv.y * view_height;
	vec3 ray_direction = -camera_basis_z;

	float safe_y = abs(ray_direction.y) > 0.00001 ? ray_direction.y : 0.00001;
	float distance_to_plane = (world_plane_y - ray_origin.y) / safe_y;
	vec3 world_position = ray_origin + ray_direction * distance_to_plane;

	// Quantising fixed XZ world coordinates makes the grain independent of the
	// viewport and camera. grain_size is a size multiplier; density controls the
	// number of base grain cells per world unit.
	vec2 grain_cell = floor(world_position.xz * grain_density / max(grain_size, 0.001));
	float noise = hash12(grain_cell + vec2(seed * 0.013, seed * 0.071)) * 2.0 - 1.0;

	original_color.rgb += noise * grain_amount;
	COLOR = clamp(original_color, 0.0, 1.0);
}
