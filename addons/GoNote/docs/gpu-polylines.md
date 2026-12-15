# GPU polylines

Use `MoldGpuPolylineRenderer` for paths whose points change frequently.
Create the paths with
`SetData`/`set_data`, animate with `UpdatePoints`/`update_points`, and dispose the
stream when finished. Disposing the owning runtime also disposes its streams.

Mold keeps a fixed ArrayMesh and stores points and segments in two floating-point textures.
Its vertex shader expands neighboring points into stroke geometry, then feeds
Godot's existing polyline coverage/color shader. Point updates upload a texture;
they do not regenerate or upload a stroke mesh. There is no compute dispatch,
RenderingDevice requirement, or GDExtension dependency.

Forward+, Mobile, and Compatibility are supported. `IsSupported`/`is_supported()`
returns false in headless mode. Browser and GPU/driver support depends on the
export target. C# retains Godot's existing .NET web-export limitation.

## Retained and authored paths

`MoldContext.Create(polyline, ..., backend: MoldPolylineBackend.Auto)` and
`create_polyline(..., MoldPolylineBackend.Mode.AUTO)` use the GPU backend when
eligible. `MoldPolyline3D.Backend`/`backend` uses the same world policy.
`IsUsingGpuBackend`/`is_using_gpu_backend` reports the node's actual allocation.
Editor previews continue using CPU meshes.

Explicit `CPU` always uses cached geometry. `Auto` selects GPU
expansion whenever the backend supports the path and material. This includes
multiple retained handles sharing the same path geometry. C# geometry revisions invalidate cached meshes after edits. It falls back
to CPU when GPU rendering is unavailable, the point count exceeds stream capacity,
the color mode is unsupported, or a custom material has not opted into the GPU
shader contract. If eligibility changes, Mold switches backends before the next rendering
update. The handle stays valid. Each GPU path currently owns a
separate draw.

`SetPolyline` replaces the geometry referenced by a retained handle.
`SetPolylinePoint` and `SetPolylinePoints` allocate replacement geometry instead
of mutating the original. When point count and closed/open topology stay unchanged,
a GPU handle reuses its carrier mesh and uploads new point data. Use explicit
streams or reserved C# geometry with prepared instances for large animated datasets.

## Create and update a stream

**C#**

Keep the runtime, stream, and point array in fields. The setup belongs in
`_Ready`, point updates in your animation method, and disposal in `_ExitTree`.
Use `using Godot;` and `using Mold;` in the script.

```csharp
MoldRuntimeInstance runtime = MoldRuntime.CreateInstance(this);
MoldGpuPolylineRenderer stream = runtime.CreateGpuPolylineRenderer();
MoldGpuPolylinePoint[] points =
[
    new(new Vector3(-1, 0, 0), 0.05f, Colors.Cyan),
    new(new Vector3( 0, 1, 0), 0.08f, Colors.White),
    new(new Vector3( 1, 0, 0), 0.05f, Colors.Magenta),
];
stream.SetData(points, [new MoldGpuPolylineRange(0, points.Length)]);
stream.Join = MoldPolylineJoin.Round;
stream.Cap = MoldPolylineCap.Round;
stream.Configure(MoldStyle.Transparent(Colors.White));

// In an animation update: reuse your point array.
points[1].Position.Y = animatedHeight;
stream.UpdatePoints(points);

// On teardown:
stream.Dispose();
runtime.Dispose();
```

**GDScript**

GDScript uses eight packed floats per point to avoid one object allocation per
animated point. The fields are **x, y, z, absolute thickness, r, g, b, a**.

```gdscript
var runtime := MoldRuntime.create_instance(self)
var stream := runtime.create_gpu_polyline_renderer()
var points := PackedFloat32Array([
    -1, 0, 0, 0.05, 0, 1, 1, 1,
     0, 1, 0, 0.08, 1, 1, 1, 1,
     1, 0, 0, 0.05, 1, 0, 1, 1,
])
stream.set_data(points, [MoldGpuPolylineRange.new(0, 3)])
stream.join = MoldPolyline.Join.ROUND
stream.cap = MoldPolyline.Cap.ROUND
stream.configure(MoldStyle.transparent(Color.WHITE))

points[9] = animated_height
stream.update_points(points)

stream.dispose()
runtime.dispose()
```

Points use absolute stroke thickness; `MoldPolylinePoint` instead multiplies a
path's base thickness. `SetPolyline`/`set_polyline` performs that conversion.
Ranges may describe multiple open or closed paths. Open paths require at least
two points; closed paths require three. The stream shares one transform, style,
render state, and sorting order across its ranges. Points and thickness must be
finite, and thickness positive. Keep those values valid on every update;
initial validation does not make later point data safe automatically.

`SetTransform`/`set_transform` sets the transform relative to the owning world.
`SetVisible`/`set_visible` controls the whole stream. Use Flat 2D for a stroke whose width is measured in its local XY plane, or
Billboard for a camera-facing ribbon through 3D points. Neither mode generates
a solid tube. See [geometry modes](#flat-2d-and-billboard-geometry).

## Curved GPU streams

The GPU polyline renderer consumes sampled points only. `SetData(points, ranges)`
and `UpdatePoints(points)` use the same point indexing; the renderer performs no
curve interpolation. `SetPolyline` uploads the retained path's render samples,
including any perceptual color samples.

For one animated C# curve, reserve geometry with `ReserveGeometry` and instances
with `PrepareStrokes`, then update the geometry store. Prepared carriers permit
point-count and topology changes within capacity. See [reserved geometry](geometry-storage.md).
GDScript retains its `MoldCurveStream` API.

For several curves in one draw, give each curve a `MoldCurveSampler`, allocate a
combined `MoldGpuPolylinePoint[]`, and use `CopyPointsTo(buffer, startIndex)` to
populate disjoint ranges. Sampling belongs to Curve; the renderer simply uploads
the combined buffer. Sampler updates preserve cached sample colors/widths; use
`SetCurve` or `UpdateCurve` to refresh the profile.

```csharp
using var sampler = new MoldCurveSampler(curve, stroke, MoldCurveSampling.Fixed(8));
var buffer = new MoldGpuPolylinePoint[sampler.SampleCount];
sampler.CopyPointsTo(buffer);
renderer.SetData(buffer, new[] { new MoldGpuPolylineRange(0, buffer.Length, curve.Closed) });
// Each frame, for a Catmull–Rom curve with the same control count:
sampler.UpdateCatmullRomPoints(positions);
sampler.CopyPointsTo(buffer);
renderer.UpdatePoints(buffer);
```

`UpdatePoints` preserves rest distances. Call `RecalculateDistances` when current
lengths should drive dashes/reveal; `MoldStrokeInstance.DistanceMode` automates this for prepared C# instances.
Fixed sampling preserves topology. Changing subdivisions/control count requires
sampler setup and renderer `SetData`. Prepared C# instances also support adaptive sampling within their reserved sample budget.

GDScript uses `MoldCurveSampler.new()` followed by `set_curve(...)`,
`update_catmull_rom_points(...)`, and
`buffer = sampler.copy_points_to(buffer, start_index)`. Packed-array copy-on-write
means its allocation characteristics differ from the C# reusable array API.


## Flat 2D and Billboard geometry

Polyline geometry is independent of the Auto/CPU backend setting. **Flat 2D**
is the default and keeps every point on one local XY plane. **Billboard** accepts
arbitrary XYZ positions and turns the ribbon width toward each rendering camera;
the centerline remains fixed in space. Point colors, thickness,
joins, caps, and local antialiasing remain available.

CPU billboards use a cached mesh containing point and neighbour attributes, with
camera-facing expansion in the ordinary vertex shader. They do not need the GPU
point stream or rebuild their mesh when a camera moves. Auto retains its normal
GPU preference and CPU fallback. Billboard width uses the largest object-axis
scale, giving the ribbon a uniform width under nonuniform object scaling.

The inspector disables individual point Z fields in Flat 2D and enables them in
Billboard. Edit Points exposes X/Y/XY for Flat 2D, and X/Y/Z/XY/XZ/YZ for Billboard.
Selecting **Flat 2D** automatically resets every point’s local Z to **0** in
one undoable action. Switching to Billboard preserves the current positions.

Custom materials that render billboard CPU meshes must support the billboard
vertex-attribute contract in the supplied shader includes.

C#: set `MoldPolylineResource.Geometry` or call `MoldGeometry.Polyline` with
`geometry: MoldPolylineGeometry.Billboard`. GDScript: set the resource’s
`geometry` to `MoldPolyline.Geometry.BILLBOARD`, or pass that mode as the
`value_geometry` argument of `MoldPolyline.new()`. For explicit GPU streams, set `Geometry`/`geometry`
before `SetData`/`set_data`.

## Progressive reveal

`handle.SetPolylineReveal(fraction)` reveals the prefix of a retained polyline by
normalized path length: 0 hides it and 1 shows the complete stroke. Finite values
are clamped to this range. Godot GDScript uses `handle.set_polyline_reveal(fraction)`.
The reveal updates instance data, without allocating new geometry or changing
point positions. It applies to built-in polyline shading; dash patterns use `SetDash` independently. Replacing polyline geometry preserves the current reveal fraction.
Keep the original path and animate the reveal fraction for drawing-on effects.

## Bounds, materials, and costs

Updates recalculate conservative CPU bounds by default. Supply a fixed animation
envelope with `SetLocalBounds`/`set_local_bounds` and pass `false` to point updates
to skip that scan. Include the full animated stroke, joins, caps, and anticipated
AA expansion in manual bounds. Automatic bounds include stroke/miter padding and
an extra local-space margin; extreme zoom-out can require a larger manual bound.

Miter, bevel, and round joins; butt, square, and round caps; per-point colors and
widths; Single/DualDirectional colors; and the existing Godot blend/depth/stencil
behavior are supported. Existing Godot blend-mode approximations still apply.
See point-color precision below for CPU custom-material requirements.

Custom materials must opt in with boolean metadata `MoldGpuPolyline = true` and
implement the GPU shader contract. C# can start with
`MoldGpuPolylineRenderer.CreateShader(mode, state)`; GDScript can assign
`MoldGpuPolylineRenderer.shader_source(mode, state)` to a Shader's `code`.
Set the metadata on the ShaderMaterial, then use `SetMaterial`/`set_material` on a
stream, or register it as the retained path's custom material. Mold duplicates the
material before setting uniforms. The custom shader owns its render modes;
changing the stream's render state does not rewrite custom shader source.
The shared `mold_gpu_polyline.gdshaderinc` exposes the point/segment texture layout
and vertex attribute generator for more extensive customization.

`SetData` records the distances along each path. Point uploads preserve those
reference distances. Call `RecalculateDistances` to refresh metrics without
replacing topology. Direct streams support `SetDash`; see [Dashed paths](dashed-paths.md).

For solid direct streams, the carrier uses 12 vertices per segment for miter
joins without round caps, otherwise 36. Dashed streams use 36 vertices per
reserved dash slot; prepared C# pools reserve their carrier at setup. The extra vertices cover the joins and caps. A change
between these layouts rebuilds the carrier; ordinary point motion does not.

<details>
<summary>Texture capacity and upload details</summary>

Point payload is 32 bytes per point and segment payload is 48 bytes per segment, plus texture row padding and engine copies.
Textures use 1024-wide rows with a maximum of 4096 rows per stream; split larger
streams. ImageTexture updates upload a whole image. GDScript packed-array copy
and byte conversion costs remain, so CPU point production and upload time should
be measured separately from GPU expansion. Shared retained paths each receive a
GPU stream under `Auto`.

</details>

## Point-color precision

CPU and GPU polylines preserve point RGBA as 32-bit floats in both language versions,
including HDR RGB values above 1. CPU meshes use the `CUSTOM3` RGBA-float
attribute; GPU streams use a floating-point texture. CPU editor previews use the same floating-point colors. Both Flat 2D and Billboard paths preserve HDR point colors.

Custom CPU polyline shaders must read point color from `CUSTOM3` instead of
`COLOR` to preserve HDR and alpha precision. Billboard
meshes store the previous point in `VERTEX`, the next point in `CUSTOM0.xyz`,
and the vertex/configuration code in `UV.x`; use the supplied shader's decoding
and billboard include when implementing custom materials.

## Try the example

Open the [C# demo](https://github.com/dklassic/MoldGodot/blob/v1.0.0/ports/csharp/examples/polyline_backend/polyline_backend.tscn)
or [GDScript demo](../examples/polyline_backend/polyline_backend.tscn).
Both show an animated wave field and provide Auto/CPU
buttons, an animation toggle, a line-count control from 8 to 1024, and frame,
point-production, and update timing readouts. They start at 128 paths with 192
points each. Topology changes only when Set is pressed or relevant exported
settings change. The timings include normal frame overhead and are not GPU timer
queries.

Both examples cache spatial wave sine/cosine tables, envelopes, and path constants
when rebuilding. Animation combines those tables with per-path temporal phases,
so trigonometric calls scale with paths rather than points. The C# example uses
`System.Numerics.Vector<float>` for batched position and thickness calculations
on supported hardware, with a scalar fallback and remainder loop. Color conversion
remains scalar. GDScript uses the cached scalar calculation. The reordered wave
math can introduce small floating-point differences from the direct sine formula;
point generation and texture upload timings remain separate.

### Dashed retained paths

`Auto` supports GPU dashes. Direct GPU streams expose `SetDash`; prepared C#
stroke instances expose `TrySetDash`, and GDScript curve streams expose `set_dash`.
Phase changes preserve their geometry buffers. See [Dashed paths](dashed-paths.md).
