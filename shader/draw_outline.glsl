#[compute]
#version 450

// Invocations in the (x, y, z) dimension.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

// Original stencil mask, horizontal distance field, and viewport color.
layout(r8ui, set = 0, binding = 0) uniform readonly uimage2D u_mask_image;
layout(r8ui, set = 0, binding = 1) uniform readonly uimage2D u_horizontal_image;
layout(rgba16f, set = 0, binding = 2) uniform image2D u_dest_image;

// Our push PushConstant.
layout(push_constant, std430) uniform Params {
    vec4 color;
    uint radius;
} params;

// perform a single pass of jump flood from image_0 to image_1
//
// Arguments:
//  stride: distance around UV to sample
void main() {
    ivec2 image_size = imageSize(u_mask_image);
    ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(coord, image_size))) {
        return;
    }

    vec4 output_color = imageLoad(u_dest_image, coord);

    // Never paint over the selected object itself.
    if (imageLoad(u_mask_image, coord).r == 0u) {
        int radius = int(params.radius);
        int radius_squared = radius * radius;

        // Each row already contains its nearest horizontal distance. Searching
        // vertically now gives the exact 2D Euclidean distance inside radius.
        for (int dy = -radius; dy <= radius; dy++) {
            int sample_y = coord.y + dy;
            if (sample_y < 0 || sample_y >= image_size.y) {
                continue;
            }

            uint encoded_dx = imageLoad(
                    u_horizontal_image, ivec2(coord.x, sample_y)).r;
            if (encoded_dx == 0u) {
                continue;
            }

            int dx = int(encoded_dx) - 1;
            if (dx * dx + dy * dy <= radius_squared) {
                output_color = params.color;
                break;
            }
        }
    }

    imageStore(u_dest_image, coord, output_color);
}
