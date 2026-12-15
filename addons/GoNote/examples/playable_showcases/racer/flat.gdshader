shader_type spatial;
render_mode unshaded, cull_back;
#define MOLD_INSTANCED
#define MOLD_BLEND_MODE 0
#define MOLD_COVERAGE_OUTPUT false
#define MOLD_CUSTOM_FRAGMENT
#define MOLD_SURFACE_NORMAL_WS
#include "res://addons/mold/runtime/rendering/mold_spatial_common.gdshaderinc"
void mold_custom_fragment(vec2 uv, vec4 fragment_coord, inout vec4 color, inout vec2 coverage) {
    float facing = dot(normalize(mold_normal_ws), normalize(vec3(-0.45, 0.85, 0.25)));
    float shade = facing > 0.5 ? 1.0 : (facing > 0.0 ? 0.76 : 0.54);
    color.rgb *= shade;
}
#include "res://addons/mold/runtime/rendering/mold_spatial_processors.gdshaderinc"
