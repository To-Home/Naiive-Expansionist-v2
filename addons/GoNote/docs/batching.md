# How batching works

Batching lets Mold draw many shapes together using Godot's `MultiMesh`.
You don't need to arrange the batches yourself, but the choices you make about
meshes and render states affect how many batches Mold needs.

A batch is a group of shapes that can use one mesh and one set of drawing
settings. Each shape still has its own transform and color.

```mermaid
flowchart LR
    A[Create or edit a shape] --> B[Find matching mesh and drawing settings]
    B --> C[Assign a batch slot]
    C --> D[Store transform and appearance]
    D --> E[Upload changed data]
    E --> F[Draw visible shapes]
```

## What can share a batch

Shapes can share a batch when they use the same mesh, blend mode,
custom-material handle, render state, and local anti-aliasing quality. Render
state includes visual layers, sorting order, depth testing and writing, stencil,
and face culling.

Transforms, colors, gradients, dashes, and emission can differ without splitting
that batch. Large retained workloads are also divided into groups of slots,
so matching shapes are not guaranteed to fit in one batch. Changing a setting
that requires a different batch moves only the affected shape. If you change it back, Mold can group it with matching shapes
again.

Dimensions and positive roundness values can differ within a rounded cuboid,
cylinder, or prism batch. The shader deforms a shared template for each instance.
Detail level, prism side count, zero versus positive roundness, hemisphere caps,
and whether a torus is partial or full affect mesh sharing.
See [mesh generation](mesh-generation.md) for more details.

## Frustum culling

`Auto` is the default culling mode. It uses GPU per-instance frustum checks for
supported retained shapes. Standalone GPU culling requires at least 2,048 instances
per batch; smaller batches use CPU batch bounds. Culling fused with active GPU LOD
bypasses this threshold. Entirely offscreen GPU batches skip compute, and standalone
culling allocates only the authored detail output. Unsupported renderers, cameras and shape/material
paths fall back to CPU batch bounds: Mold calculates each batch's AABB and Godot
rejects batches outside the view. A partly visible CPU batch can still draw
individual shapes that are off screen.

Choose `BatchBounds` to force that CPU path, `None` for Off, or `FrustumGPU` for GPU
culling with Off fallback. C# uses `CullingMode.Auto`; GDScript uses
`CullingMode.AUTO`.

Set `Culling` to `MoldWorldSettings.CullingMode.FrustumGPU` in C#, or `culling_mode`
to `MoldWorldSettings.CullingMode.FRUSTUM_GPU` in GDScript, for compute frustum culling.
It works independently of LOD, including with LOD Off. Supported retained opaque
and dither 3D primitives are tested using conservative bounding spheres, then
compacted into indirect draws. Unsupported devices, cameras and shape/material
paths behave as `None` (Off), without falling back to CPU batch-bounds culling.
Engine visibility/layer handling still applies.

Set `Culling` to `None` in C#, or `culling_mode` to
`MoldWorldSettings.CullingMode.NONE` in GDScript, if you want to skip Mold's
bounds calculation. If your shader moves vertices beyond their normal bounds,
add `CullingBoundsPadding`/`culling_bounds_padding` to leave enough room.

Calculating bounds has a CPU cost. If most shapes are always on screen,
benchmark both options before choosing. The [performance guide](performance.md)
goes through this trade-off.

## Auto LOD

LOD lowers mesh detail when a shape takes up less screen space. Mold uses the
viewport's active `Camera3D` and never chooses a detail level above the one you
authored.

Choose the execution backend separately from the transition mode:

- `Auto` (default) uses GPU selection and indirect draws where supported, with
  CPU fallback for unsupported devices, cameras, or shapes.
- `CPU` selects detail on the CPU and moves shapes into the matching mesh batches.
- `Off` keeps authored mesh detail and disables automatic LOD.
- `GPU` uses GPU LOD where supported and otherwise behaves as `Off`, keeping
  authored detail. It never falls back to CPU selection.

Set `LodBackend = MoldLodBackend.Auto` in C#, or
`lod_backend = MoldWorldSettings.LodBackend.AUTO` in GDScript.
Settings are captured when the world is initialized; recreate it to change the
backend. The Auto LOD sample exposes every LOD backend, transition and detail mode.
Culling is fixed to `None` in this sample to isolate LOD behavior.
Off or Manual enables the fixed-detail selector.

The transition modes remain:

- `Continuous`, the default, fades between two mesh detail levels using
  dithering. Both meshes are drawn during the transition.
- `Discreet` switches between levels directly. A small threshold margin
  (hysteresis) stops shapes from switching back and forth near a boundary.
- `Manual` keeps the detail you authored. This is a useful choice for a fixed
  camera or UI where you already know how much detail you need.

2D shapes drawn with shader masks, polylines, unrounded cuboids, and unrounded regular prisms keep
fixed meshes. Auto LOD does not simplify them.

`LodThresholdPixels` sets the screen-size boundaries, and `LodBias` shifts the
quality choice. `LodEvaluationBudget` limits how many CPU-managed retained entries Mold
checks in a frame, taking turns through the list. With an orthographic camera,
Mold can skip repeat checks until a relevant camera, viewport, or shape change.

These examples show the default quality settings:

```csharp
var settings = new MoldWorldSettings
{
    LocalAaQuality = MoldLocalAaQuality.High,
    LodBackend = MoldLodBackend.Auto,
    LodMode = MoldLodMode.Continuous,
    LodThresholdPixels = new Vector4(16, 32, 64, 128),
    LodEvaluationBudget = 4096,
};
```

```gdscript
var settings := MoldWorldSettings.new()
settings.local_aa_quality = MoldWorldSettings.LocalAaQuality.HIGH
settings.lod_backend = MoldWorldSettings.LodBackend.AUTO
settings.lod_mode = MoldWorldSettings.LodMode.CONTINUOUS
settings.lod_threshold_pixels = Vector4(16.0, 32.0, 64.0, 128.0)
settings.lod_evaluation_budget = 4096
```

Use `MoldLodMode.Discreet` or `MoldLodMode.Manual` in C#, and
`MoldWorldSettings.LodMode.DISCREET` or `.MANUAL` in GDScript, to change modes.
Statistics report CPU counts by detail level, CPU transitions and CPU batch
changes. `GpuLodSourceCount` / `gpu_lod_source_count` reports sources assigned to GPU LOD.
GPU tier/visibility counts are not read back during rendering.

### GPU path and fallback

GPU LOD currently handles retained, eligible 3D primitives with Opaque or Dither
materials. Custom materials, ordinary transparency, immediate shapes, and shapes
without GPU LOD support use CPU selection in `Auto` and authored detail in `GPU`.
`Manual` disables selection with every backend.

Both C# and GDScript use the same compute backend on Godot 4.7 RenderingDevice
renderers (Mobile and Forward+). Compatibility, headless, XR, unavailable compute
resources, or failed indirect-buffer setup use CPU LOD in `Auto` and authored
detail in `GPU`. Selection follows the world viewport's active camera. The backend runs before scene rendering.
`BatchBounds` retains engine batch culling; `FrustumGPU` culling adds per-instance
compute rejection and can also run with CPU LOD or LOD Off.

The GPU checks every eligible shape each frame and groups the results by detail
level. It uses the same thresholds and transition rules, then draws those groups
with the cached meshes. It does not build new meshes on the GPU. Output storage
grows with batch capacity and the number of detail levels.
Small batches may be faster on the CPU; measure before assuming a speedup.

Buffers and upload storage are reused. Creation, capacity growth and first use of
a camera/batch allocate resources; warmed dispatch and transform/color updates
introduce no managed allocations.

## Updating many shapes

Use the bulk APIs when you are changing a lot of shapes at once:

| Change | C# | GDScript |
| --- | --- | --- |
| Positions | `UpdatePositions()` | `update_positions_bulk()` |
| Full transforms | `UpdateTransforms()` | `update_transforms_bulk()` |
| Colors | `UpdateColors()` | `update_colors_bulk()` |
| Line endpoints | `UpdateLinePositions()` | `update_line_positions_bulk()` |

Pass matching arrays, or spans in C#, for handles and values. Mold reads them
during the call, skips invalid handles, and uses the last value if you include
a handle more than once.

See [bulk position updates](bulk-position-updates.md) for backend selection
and update examples.

Mold tracks changed transforms separately from changed properties. Position-only
updates reuse the existing rotation, scale, and shape bounds where possible.
Only the affected groups need their bounds recalculated. Bounds can shrink
after a move or removal, as well as grow.

C# defaults to `MoldPositionUpdateMode.SIMD` for its bounds work. It uses
`System.Numerics.Vector4` when hardware acceleration is available and the group
is large enough; otherwise it uses the scalar calculation. You can select
`Managed` if you want to compare the two on your target hardware.

Unchanged batches usually skip uploads. When an upload is needed, Godot
still receives a complete transform buffer or property texture for the batch's
allocated capacity. Updating fewer CPU records does not mean Mold sends only
those bytes to the GPU. Changes to detail selection or visibility can also require another upload.

## Anti-aliasing and render state

Local anti-aliasing quality is a world setting. `High` gives the smoothest
diagonal edges, `Medium` uses a cheaper approximation, and `Off` leaves hard
edges. Set `LocalAaQuality`/`local_aa_quality` before creating the runtime.

Face culling is disabled by default. Use `MoldFaceCull.Back` in C# or
`MoldRenderState.FaceCull.BACK` in GDScript when you want to hide back faces.
Depth and stencil settings are covered in [blending](blending.md).
