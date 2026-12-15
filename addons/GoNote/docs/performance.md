# Performance

I start with the default settings, then measure the scene I actually want to
ship. Shape count alone does not tell you the cost: screen coverage, material
changes, moving points, and overlapping transparency all matter. Compare full
frame time in a build on your target hardware, and use the
[metrics guide](performance-metrics.md) to find where the time goes.

## First-use shader compilation

Creating a previously unused material or render-state variant can trigger shader
compilation and resource initialization. Warm up the shapes, materials, and
renderer modes used by your workload before measuring steady-state performance.
Record first-use costs separately, and compare exported builds on target hardware.
The exact cost depends on the Godot renderer and graphics driver.

## Frustum culling

Culling skips shapes outside the camera's view. Checking visibility also takes
work, so drawing directly can be cheaper when nearly everything is on screen.

| Mode | Behavior |
| --- | --- |
| `Auto` (default) | Uses GPU checks for supported retained batches of at least 2,048 instances, with batch-bounds fallback. Active GPU LOD performs its own checks without this threshold. |
| `BatchBounds` | Computes a box around each MultiMesh and lets Godot reject it. A partly visible batch can still draw offscreen shapes. |
| `FrustumGPU` | Checks supported instances on the GPU; unsupported paths behave as `None`. |
| `None` | Skips Mold's bounds calculation. |

Entirely offscreen GPU batches skip compute work. Compare Auto and BatchBounds
with your scene's actual camera and distribution; the
[batching guide](batching.md#frustum-culling) lists eligibility and fallbacks.

## Auto LOD

Level of detail (LOD) uses simpler meshes for shapes that look small on screen.
It can save considerable drawing work when the camera moves between close and
distant views. There are three costs to account for:

- Selecting a level takes CPU or GPU work, depending on the backend.
- Keeping several detail levels ready uses more mesh and output-buffer memory.
- A Continuous transition draws both levels while they fade, so it temporarily
  does more work than drawing either level alone.

For a fixed isometric camera, manually choosing each shape's detail may be
simpler and faster. See [batching](batching.md#auto-lod) for the backend,
threshold, and transition controls.

## Batch operation and backend choices

Use `MoldContext` bulk calls when many shapes change together:

| Change | C# | GDScript |
| --- | --- | --- |
| Positions | `UpdatePositions` | `update_positions_bulk` |
| Full transforms | `UpdateTransforms` | `update_transforms_bulk` |
| Colors | `UpdateColors` | `update_colors_bulk` |
| Line endpoints | `UpdateLinePositions` | `update_line_positions_bulk` |

Keep the input arrays and reuse them. These calls reduce repeated API work, but
Godot still receives a complete transform buffer or property texture when a
batch needs uploading.

C# offers `Managed` and `SIMD` for position bounds calculations. SIMD, the
default, calculates several values together with `System.Numerics` when hardware
acceleration is available. Small groups and unsupported hardware use ordinary
scalar calculations. Both finish before returning; neither schedules worker
threads. GDScript has its own synchronous implementation.

Compare the modes in your build before choosing one. See
[bulk position updates](bulk-position-updates.md) for complete examples.

## Mesh generation

Many dimension and roundness edits happen in the vertex shader and reuse the
same mesh. Changes to topology, such as prism side count or mesh detail, may
need another cached mesh. Reuse geometry when its points have not changed;
use GPU streams or reserved C# geometry with prepared instances for frequently animated points. See
[mesh generation](mesh-generation.md) for what Mold can share.

## Local anti-aliasing for 2D shapes

Local anti-aliasing smooths a shape's boundary by estimating how quickly its
edge crosses a pixel. It adds a little work to each shaded pixel, which can add
up when large shapes overlap.

- `High`, the default, measures the edge in both screen directions for smoother
  diagonal coverage.
- `Medium` uses the cheaper `fwidth` approximation.
- `Off` leaves hard edges.

Compare High and Medium at your target resolution before trading away quality.

## Oklab colorspace blending

Oklab can make a gradient's brightness and hue feel more even. It needs extra
color conversions in the shader, so use it where you can see a useful difference.
Linear RGB remains the cheaper default. The [blending guide](blending.md)
explains how to choose a color interpolation mode.

## Transparent ordering

Choose transparency by looking at both the image and the measured cost:

| Mode | What to look for | Main cost |
| --- | --- | --- |
| `NativeCompatible` | Matches the engine's object sorting, including its limitations at intersections. | More individual objects to prepare and submit. |
| `Batched` | Works well when layers have a clear order; overlaps can expose sorting errors. | Low ordering overhead, while pixel overdraw still matters. |
| `WeightedBlended` | Stable approximate overlaps; colors can mix differently from sorted transparency. | Additional draws and render-target storage. |
| `AdaptiveVoxel` | Estimates depth-layer visibility for complex overlaps; still approximate. | Three drawing passes, compute work, and additional storage. |

There is no fixed speed ranking for every scene. In particular, AdaptiveVoxel's
cost depends on overlap and depth complexity; do not assume it costs the same
as WeightedBlended. Compare both at the resolution and overlap your game uses.
Opaque shapes keep their normal batched path in every ordering mode.

See [transparent ordering](transparent-ordering.md) for setup and examples.
