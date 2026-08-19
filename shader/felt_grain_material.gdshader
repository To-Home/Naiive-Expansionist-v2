// Material overlay that reads the mesh's already-rendered colour while keeping
// its procedural grain locked to the mesh's own local 3D coordinates.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

group_uniforms Adobe_Style_Grain;
uniform float grain_scale : hint_range(1.0, 250.0, 1.0) = 30.0;
uniform float color_fuzz : hint_range(0.0, 0.5, 0.005) = 0.11;
uniform float brightness_fuzz : hint_range(0.0, 0.25, 0.005) = 0.035;
uniform float overlay_opacity : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float seed : hint_range(0.0, 1000.0, 0.01) = 1.0;

varying vec3 grain_local_position;

// Vector hash without sin(), textures, loops, or neighbouring samples.
vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

void vertex() {
	// VERTEX is object-local, so the field follows the mesh's translation,
	// rotation, and scale instead of following the camera.
	grain_local_position = VERTEX;
}

void fragment() {
	vec3 source = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	vec3 grain_position = grain_local_position * grain_scale + vec3(seed * 13.7, seed * 37.1, seed * 71.9);
	// Rotate the cell grid so its boundaries do not align with ordinary box
	// faces. One hash now replaces the previous eight-corner/24-sine noise.
	vec3 rotated_position = vec3(
		dot(grain_position, vec3(0.819, 0.438, 0.374)),
		dot(grain_position, vec3(-0.352, 0.894, -0.279)),
		dot(grain_position, vec3(-0.483, 0.096, 0.870))
	);
	vec3 noise = hash33(floor(rotated_position)) * 2.0 - 1.0;

	// Fade grain once a cell becomes smaller than a pixel. This prevents
	// distance shimmer and skips increasingly pointless colour variation.
	float cell_footprint = max(length(dFdx(rotated_position)), length(dFdy(rotated_position)));
	noise *= 1.0 - smoothstep(0.75, 1.5, cell_footprint);

	float source_luma = dot(source, vec3(0.2126, 0.7152, 0.0722));
	float brightness_noise = dot(noise, vec3(0.333333));

	// Remove luminance from the RGB noise. Most visible grain is colourful
	// variation related to the source instead of isolated black/white pixels.
	vec3 chroma_noise = noise - vec3(dot(noise, vec3(0.2126, 0.7152, 0.0722)));
	float chroma_room = 0.08 + source_luma * 0.32;
	vec3 result = source + chroma_noise * color_fuzz * chroma_room;

	// Keep brightness changes relative and tightly bounded.
	result *= 1.0 + brightness_noise * brightness_fuzz;

	ALBEDO = max(result, vec3(0.0));
	ALPHA = overlay_opacity;
}
