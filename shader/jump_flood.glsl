#[compute]
#version 450

// Invocations in the (x, y, z) dimension.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

// Binary stencil mask and encoded horizontal distance.
layout(r8ui, set = 0, binding = 0) uniform readonly uimage2D u_src_image;
layout(r8ui, set = 0, binding = 1) uniform writeonly uimage2D u_dest_image;

// Our push PushConstant.
layout(push_constant, std430) uniform Params {
    uint radius;
} params;

// Store nearest horizontal distance + 1. Zero means no selected pixel was
// found in range. Since radius is capped below 255, this fits exactly in R8UI.
void main() {
    ivec2 image_size = imageSize(u_src_image);
    ivec2 pos = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(pos, image_size))) {
        return;
    }

    uint best_encoded_distance = 0u;
    int radius = int(params.radius);
    for (int dx = -radius; dx <= radius; dx++) {
        int sample_x = pos.x + dx;
        if (sample_x < 0 || sample_x >= image_size.x) {
            continue;
        }
        // Only classification 1 is an outline source. Classification 2 is a
        // protected pixel and must never seed the distance field.
        if (imageLoad(u_src_image, ivec2(sample_x, pos.y)).r == 1u) {
            uint encoded_distance = uint(abs(dx)) + 1u;
            if (best_encoded_distance == 0u ||
                    encoded_distance < best_encoded_distance) {
                best_encoded_distance = encoded_distance;
            }
        }
    }

    imageStore(u_dest_image, pos, uvec4(best_encoded_distance, 0, 0, 0));
}
