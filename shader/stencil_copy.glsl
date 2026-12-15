#[vertex]
#version 450 core
layout(location = 0) in vec3 vertex_attrib;

void main()
{
    gl_Position = vec4(vertex_attrib, 1.0);
}

#[fragment]
#version 450 core
layout (location = 0) out uint frag_mask;
layout (set = 0, binding = 0) uniform FrameData {
    vec2 resolution;
};

layout(push_constant, std430) uniform Params {
    uint mask_value;
} params;

void main() {
    // Reference resolution so the uniform block remains part of the pipeline.
    bool inside_target = gl_FragCoord.x <= resolution.x &&
                         gl_FragCoord.y <= resolution.y;
    frag_mask = inside_target ? params.mask_value : 0u;
}
