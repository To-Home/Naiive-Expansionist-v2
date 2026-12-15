# Polygons

Use `MoldPolygon` for a filled outline that you define with points in the local
XY plane. It can bulge outward or turn inward, and each point can carry a color.
List the points around the boundary without repeating the first one. The outline
must not cross itself or contain holes.

Mold splits the outline into triangles on the CPU, or you can supply triangle
indices yourself. You can list the boundary clockwise or counterclockwise.
Mold checks counts and index ranges, but it does not repair invalid geometry or
prove that supplied triangles fill the outline correctly.

## Backends and lifetime

Create through a Mold context. The returned `MoldPolygonRenderer` is a retained,
world-owned object with `SetPolygon`, `SetData`, `UpdatePoints`, `SetTransform`,
`SetStyle`, `SetColor`, `SetRenderState`, `SetVisible`, and `Dispose`/`Release`.
GDScript uses snake_case. Disposing the owning runtime disposes its polygons.
This renderer is separate from `MoldHandle`; polygons are not submitted through
immediate drawing or the ordinary shape bulk-update API.

`MoldPolygonBackend.Auto` is the default. It uses GPU vertex fetching when
supported and otherwise creates a CPU mesh. `CPU` always bakes mesh vertices.
Changing `Backend` switches allocation. `IsUsingGpuBackend` reports the actual
selection. Both paths retain the mesh when only transform/style/visibility changes.
Each polygon currently owns one draw; immutable polygons do not share cached meshes.

`SetPolygon`/`SetData` replaces geometry and connectivity. `UpdatePoints` preserves
the existing triangles and vertex count, uploads new positions/colors, and
rebuilds vertex geometry only on CPU. Omitted update colors preserve the previous
colors. **A valid contour alone does not guarantee its old triangulation remains
valid after deformation.** The caller owns that constraint too. Call `SetData`
again to retriangulate, or provide replacement triangle indices.

Bounds are recalculated by default. Use `SetLocalBounds` and disable bounds
recalculation on point updates when supplying a fixed animation envelope.

## Local AA and color

Both backends smooth the boundary by measuring each pixel's distance from the
outline, using Mold's Off/Medium/High anti-aliasing settings. The internal
triangle edges do not create seams. To avoid overlapping fringe triangles at reflex corners,
the approximately one-pixel AA transition lies **inside** the contour. This is an
inward filter, rather than the centered, expanded support used by polyline strokes.
Very thin polygons can lose coverage; this is not exact pixel-area integration.

Every shaded pixel checks every boundary edge. Doubling the number of points
roughly doubles that part of the pixel work, so measure large, detailed polygons
that cover much of the screen. GPU avoids rebuilding vertex geometry; it does not eliminate CPU
triangulation, input copies, bounds scans, or whole point-texture uploads.

Point colors blend across the whole outline and multiply the Mold style. The
formula, called *mean-value coordinates*, makes that blend independent of the
triangles used to fill it. It preserves point colors and blends linearly along each boundary edge. Signed weights handle concave contours;
these can overshoot the input color range. Color evaluation also checks every boundary point for each shaded pixel. See [Hormann and Floater](https://www.inf.usi.ch/hormann/papers/Hormann.2006.MVC.pdf)
for the interpolation formula. Oklab remains available
for the style's dual directional; it does not change vertex-color interpolation.
Built-in Single and DualDirectional styles and the existing blend/depth/stencil state
are supported. Custom materials are not supported by this renderer. Opaque edge coverage depends on the existing MSAA/coverage
behavior; use Transparent for smooth alpha edges without MSAA.

## Create and update polygons

Both GDScript and C# support Auto and CPU. Headless mode selects CPU.
The point texture uses RGBA32F, two texels per vertex, in 1024-wide rows with a
4096-row limit. The CPU path also reads this texture in the fragment shader for
boundary AA. Both backends evaluate colors from the floating-point texture, preserving
float/HDR precision. Forward+, Mobile and Compatibility use the
same coverage implementation.

```gdscript
var polygon := MoldPolygon.new(
    PackedVector3Array([Vector3(-1,-1,0), Vector3(1,-1,0), Vector3(0,1,0)]),
    PackedColorArray([Color.RED, Color.GREEN, Color.BLUE]))
var renderer := MoldRuntime.for_node(self).create_polygon(polygon)
# Explicit CPU:
renderer.backend = MoldPolygonBackend.Mode.CPU
```

```csharp
var polygon = new MoldPolygon(
    new Vector3[] { new(-1,-1,0), new(1,-1,0), new(0,1,0) },
    new Color[] { Colors.Red, Colors.Green, Colors.Blue });
var renderer = MoldRuntime.For(this).Create(polygon); // Auto
renderer.Backend = MoldPolygonBackend.CPU;
```

## Authoring in the editor

`MoldPolygon3D` and `MoldPolygonResource` expose the geometry, style and backend
in the Inspector. Each **Points** entry groups its **Position** and **Color**. Moving,
reordering or removing an entry keeps its color attached. Nested point edits refresh
the preview automatically. Use `SetPointPosition(i, value)` / `SetPointColor(i, value)` in C# or
`set_point_position(i, value)` / `set_point_color(i, value)` in GDScript.
The `Points`/`points` getter is a read-only snapshot. **Triangulation** selects **EarClipping** (default, supports simple convex and
concave contours) or **FastConvexOnly** (a linear-time triangle fan). FastConvexOnly
requires convex input; the caller is responsible for that constraint. Editor previews use CPU. Change resource properties or call
`Refresh` after editing an array in place (GDScript: `refresh`). Repeated changes
in the same operation are combined into one deferred refresh. Transform and
visibility changes use node notifications, without a per-node frame callback.

Paint and Pencil outlines require at least three points on one local XY plane,
with every edge (including the closing edge) at least 0.000001 units long in XY.
Moving a point out of plane or collapsing an edge temporarily hides the node's
fill and outline and displays a configuration warning. Repairing the points
restores rendering automatically; validation preserves the authored coordinates.
