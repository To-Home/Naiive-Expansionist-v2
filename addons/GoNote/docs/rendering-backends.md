# Rendering backends

Mold uses the renderer selected by your project. Check colors, transparency,
and masks in the renderer and build you plan to ship.

## Choose a renderer

Forward+, Mobile, and Compatibility are supported. Forward+ is the visual
reference, and Mobile should look similar. Compatibility uses an LDR/sRGB
framebuffer, so HDR emission and advanced blending can look different.

GDScript and C# use the same shape and color approach. C# requires Godot
.NET; use GDScript for web exports.

## Optional order-independent transparency

Overlapping transparent shapes can appear in the wrong order when the engine
sorts whole objects. **Order-independent transparency (OIT)** combines their
contributions without relying on that object order. Mold provides two choices:

- **WeightedBlended** gives stable, approximate overlaps with relatively little
  extra work.
- **AdaptiveVoxel** estimates visibility across depth layers in three drawing
  passes, with additional compute work and storage.

Both add memory and rendering work, and both can mix nearby surfaces incorrectly.
Use OIT when it improves your scene enough to justify that cost.

All OIT modes are available in Forward+ and Mobile; Compatibility keeps native
blending. Supported shapes and the order relative to native transparency depend
on the renderer.

See [when to use OIT, setup, and limitations](transparent-ordering.md)
and its [performance implications](performance.md#transparent-ordering).

## Colors and effects

Ordinary colors and gradients are adjusted for the renderer's output color
space. This keeps their brightness similar, but does not make every blend
result identical. Some advanced blend modes use approximations in spatial
shaders. See [blending](blending.md) for the supported behavior.

## Depth and stencil

The MultiMesh spatial-shader path supports `LessEqual`, `Greater`, and `Always`
depth tests. Stencil supports reading, writing, and depth-fail writes. A stencil
reader uses the transparent pass, including for otherwise opaque shapes.

Custom shaders own their depth, blend, face-culling, and stencil declarations.
See [custom materials](custom-materials.md) before overriding their render state.

## UI and limitations

Use `MoldPrimitiveControl`, `MoldPolylineControl`, `MoldCurveControl`, and
`MoldPolygonControl` for native Canvas UI. They fit
into `Control` layouts and clipping alongside Godot text and interaction nodes.
A camera-aligned 3D plane is also useful when a HUD should share the scene's
depth or post-processing. See [UI rendering](ui-rendering.md) for both setups.

GPU polylines work through textures and spatial shaders without a
`RenderingDevice` dependency. Headless mode cannot use that backend. Browser and GPU support depends on the
export target; see [GPU polylines](gpu-polylines.md).
