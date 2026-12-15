shader_type spatial;
render_mode unshaded, cull_back;

#include "res://addons/mold/runtime/rendering/mold_rounded_primitive.gdshaderinc"
uniform vec4 rounded_shape = vec4(0.0);
varying vec3 object_normal;

void vertex() {
	if (rounded_shape.x > 2.5) mold_deform_rounded(rounded_shape, CUSTOM0, VERTEX, NORMAL);
	object_normal = normalize(NORMAL);
}

void fragment() {
	ALBEDO = normalize(object_normal) * 0.5 + vec3(0.5);
}
