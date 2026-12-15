# Using Mold in code

Create a runtime, keep the handles for shapes that persist, and update them
as the game changes. This guide collects the code workflow; start with the
[main README](../DOCUMENTATION.md) for installation and examples.

## Create and manage a runtime

For procedural content, create and keep your own `MoldRuntimeInstance`.
This gives your system its own settings, capacity, mesh cache, and immediate
frame. You are responsible for disposing it when the system is done.

Use `MoldRuntime.CreateInstance(this)` in C# or
`MoldRuntime.create_instance(self)` in GDScript. The language guides include
complete scripts with creation and cleanup:

- [C# runtime example](../ports/csharp/README.md#create-a-runtime-you-own)
- [GDScript runtime example](../ports/gdscript/README.md#create-a-runtime-you-own)

For a small script or quick prototype, `MoldRuntime.Create(...)`/`create(...)`
uses a shared runtime. It survives scene changes, so release every retained
handle. `MoldRuntime.For(...)`/`for_node(...)` shares a runtime within a scene
or `SubViewport`. See [architecture](architecture.md) for ownership choices.

## Create shapes and styles

Rectangles and cylinders have line modes, available through
`MoldShape.Line2D`/`line_2d` and `MoldShape.Line3D`/`line_3d`.
Thickness is the full line width. Use `SetLinePositions`/`set_line_positions`
to change local endpoints, or the handle's transform to move the whole line.

2D shapes can face the camera with `WithBillboard`/`with_billboard`.
`FaceCamera` turns toward the camera; `FaceCameraY` rotates only around world Y.
Rounded 3D shapes fit their edges to their proportions in the vertex shader.
`SetShape`/`set_shape` preserves circular fillets while reusing the template when
topology stays the same. `SetScale`/`set_scale` stretches the resulting shape.

The language guides cover partial shapes, polylines, colors, gradients, and dashes:

- [C# shapes and styles](../ports/csharp/README.md#lines-and-rounded-shapes)
- [GDScript shapes and styles](../ports/gdscript/README.md#lines-and-rounded-shapes)

See [blending](blending.md) for blend modes and color interpolation, and
[mesh generation](mesh-generation.md) for mesh reuse.

## Update and draw each frame

Keep handles for shapes that persist. Move, recolor, or resize them as values
change instead of releasing and recreating them every frame.

For many shapes at once, use the bulk position, color, transform, or line-endpoint
APIs. These methods read matching arrays during the call; C# also accepts spans.
Call Mold APIs on the main thread.

For content you want to describe again each frame, use the immediate API.
Starting another immediate frame replaces the previous one for that context,
so keep those calls coordinated. Immediate shapes do not use retained handles.

GDScript immediate drawing uses a persistent `MoldImmediateRecorder` created by
`create_immediate_recorder()`, with a fresh token from `begin()` for each frame.
C# immediate drawing uses `BeginImmediate()` to obtain a frame-local drawing context.

`MoldImmediateDrawer3D` supports camera-driven drawing and editor previews.
The language guides include complete examples:

- [C# immediate drawing](../ports/csharp/README.md#immediate-drawing)
- [GDScript immediate drawing](../ports/gdscript/README.md#immediate-drawing)

## Polylines and curves

For allocation-free C# creation and updates, use [reserved geometry stores and prepared instances](geometry-storage.md).

`MoldPolyline` connects explicit points with straight segments. It owns closure,
per-point colors/widths, joins/caps, and dash settings. Geometric interpolation and
subdivision settings belong exclusively to `MoldCurve` and `MoldCurveSampling`.
`PointColorInterpolation` still selects Linear RGB or Oklab color blending.

```csharp
var curve = MoldGeometry.CatmullRom(positions, closed: false,
    parameterization: MoldCurveParameterization.Uniform);
var path = curve.ToPolyline(new MoldStroke(.05f), MoldCurveSampling.Fixed(8));
```

Catmull–Rom defaults to centripetal parameterization. Uniform parameterization is also available.
Curve profiles carry color and width; authored anchor attributes follow
traveled distance within each span. The baked polyline retains its source evaluator.
See [curves](curves.md) for authoring and runtime updates.


## Arbitrary polygons

Create a `MoldPolygon` through a context (`Create` / `create_polygon`). The returned `MoldPolygonRenderer` defaults to Auto with CPU fallback. See [Polygons](polygons.md) for updates, per-vertex colors, and local-AA behavior.

## Native UI backend

`MoldControl` and its shape, polyline, curve and polygon subclasses render through
native CanvasItem meshes, independently of `MoldWorld`. C# UI classes are in `Mold.UI`.
`MoldUiLayer` owns native Controls through generation-checked `MoldUiHandle`s.
See [UI rendering](ui-rendering.md) for coordinate, sizing, lifetime and material
contracts, native clipping, editor point tools, and retained API examples.


## Ellipsoids and ellipses

`MoldShape.Ellipsoid(size, detail)` uses full width, height, and depth and reuses
Sphere's mesh and detail levels. `MoldShape.Ellipse(size, startRadians, spanRadians)`
uses full width and height. `MoldShape.EllipseRim(size, thickness, startRadians,
spanRadians, dash)` uses the **centerline** width and height; its outer dimensions
are `size + thickness`. Dimension types are Vector3 / Vector2.

Ellipse and EllipseRim support UI and world rendering, angular spans, and world
billboards. As with Disc, angle zero is +Y and advances toward +X. On an ellipse,
the boundary point is `(width/2 * sin(angle), height/2 * cos(angle))`; angles are
parameters of the ellipse, not polar angles after stretching. Partial rims use
radial cuts. Full spans close the shape.

EllipseRim thickness is constant in authored local units. Dash length and spacing
follow the centerline arc length, including partial spans. All existing dash types,
snap modes, and offsets apply. The inner hole disappears when the rim becomes
thick enough. Object transforms subsequently stretch both thickness and dashes.
UI rectangle sizing fits the outer rim into the control's rectangle.

Dimensions must be finite and nonnegative. Zero dimensions, zero rim thickness,
or zero planar span produce an empty shape. The ellipse distance uses a bounded
20-step solve, and arc length uses eight-point quadrature per quadrant. Very
elongated ellipsoids may need higher mesh detail for a smooth silhouette.

The circular filled primitive is `Disc`; its centered rim is `DiscRim`.
`Ring` has been removed, and all bundled call sites use `DiscRim` directly.
There are no compatibility aliases or runtime migration helpers.

GDScript factories are `ellipsoid`, `ellipse`, `ellipse_rim`, `disc`, and `disc_rim`.
