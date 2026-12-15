# Curves

Use a curve when you want to edit a smooth path through points or handles.
`MoldCurve` stores the path, while `MoldStroke` gives it width, joins, caps, and
optional color or width variation. Mold samples the curve into a polyline for
rendering, so the same stroke materials and reveal controls apply.

```mermaid
flowchart LR
    A[Editable points and handles] --> B[MoldCurve]
    B --> C[Sample positions along the curve]
    D[Stroke width, caps, colors] --> E[MoldPolyline]
    C --> E
    E --> F[CPU mesh or GPU stroke]
    B --> G[Distance table for path-following motion]
```

In C#, curves are generation-checked value handles into owned geometry storage.
Use reserved stores and prepared instances for allocation-free runtime updates;
see [reserved C# geometry](geometry-storage.md). Allocating authoring snapshots
remain available through `MoldGeometry`. GDScript retains immutable curve objects.

## Supported families

| Family | Authored controls | Notes |
| --- | --- | --- |
| Cubic Bézier | Anchors with relative incoming/outgoing offsets | Explicit handles; exact subdivision through knot insertion |
| Quadratic Bézier | Alternating anchor, control, anchor | Closed paths must repeat their initial endpoint |
| Hermite | Anchors and separate incoming/outgoing derivatives | Derivatives are per span; displayed handle offsets are `-incoming/3` and `outgoing/3` |
| Catmull–Rom | Interpolation points | Uniform, centripetal (default), or chordal spacing |
| B-spline | Control polygon, degree, knot vector | Degrees 1–32; empty knot vector generates clamped uniform knots |
| NURBS | B-spline controls plus positive weights | Rational evaluation and knot insertion |
| Linear | Points | Exact line spans |

Start with cubic Bézier if you want direct control over the handles, or
Catmull–Rom if you want a curve that passes through the points you place.
The other families are useful when importing or calculating a particular spline.

<details>
<summary>Closed paths, knot vectors, and input limits</summary>

`Closed` wraps Bézier, Hermite, Catmull–Rom, and linear paths. For B-splines/NURBS it selects a periodic uniform knot vector and extends the control sequence internally; do not repeat the first controls or supply a custom periodic knot vector. Open splines accept clamped or unclamped nondecreasing knot vectors with `controlCount + degree + 1` entries. Interior knot multiplicities greater than the degree, nonpositive weights, nonfinite inputs, and empty domains are rejected. Periodic knot insertion is currently unsupported.

</details>

## Parameters, sampling, and distance

`Evaluate(t)` uses a value from 0 to 1: 0 is the start and 1 is the end. Halfway
through that parameter is not necessarily halfway along the path's length.
Use a distance table when an object should travel a fixed distance or move at a
steady speed. Values outside 0–1 clamp to the ends.

For polynomial chains, each span gets an equal part of the parameter range;
B-splines follow their knot spans. A derivative describes direction and speed
with respect to that parameter. At a join, it uses the outgoing side unless you
request the incoming side. A curve collapsed to one point has zero length and
no meaningful tangent.

Choose **Fixed** sampling for a predictable number of segments per span.
Choose **Adaptive** when you want more points around bends and fewer on straighter
sections. Its tolerance is measured in local units; the depth and point limits
cap how much work it can do. Exceeding either budget reports a failure instead
of silently accepting an under-sampled curve. The sampler examines whole spans,
so a loop whose midpoint returns to the start is not mistaken for a straight line.
Closed strokes need at least three rendered points and omit a duplicated end sample.

A distance table maps distance along the path to a curve position. Build it once
and reuse it until the curve changes. It is an approximation, including along
straight spans where parameter speed varies. Its tolerance controls local
refinement, so it does not guarantee that the total length is within that same
error. Distances clamp to the path endpoints.

Bézier subdivision and B-spline knot insertion preserve geometric shape. Bézier insertion can redistribute normalized parameter because polynomial-chain spans have equal parameter widths. Changing the authoring family is not a shape-preserving conversion. The Godot Inspector adjusts the control layout for quadratic paths and distinct Catmull–Rom anchors, clamps B-spline/NURBS degree to the available controls, and resets incompatible knot vectors. One Undo restores the previous family, point values, degree, and knots. Direct assignments preserve the supplied fields. Incomplete authoring layouts remain editable and must be repaired before runtime conversion.

`Flat2D` requires every native control to lie in one local XY plane. `Billboard` accepts spatial controls and produces a camera-facing stroke. Changing authoring geometry to Flat2D flattens positions and tangents through the editor's undo system.

## Ownership and updates

Retained curve creation returns a normal `MoldHandle`. Geometry replacement, stroke settings, sampling, reveal, visibility, style, transforms, and backend selection use that handle. Backend changes preserve its identity. Auto uses the existing GPU stroke backend when eligible, with CPU fallback for incompatible materials or unsupported rendering. Forced CPU enables shared cached mesh batching. Fully collapsed retained curves are hidden.

To edit a curve, replace its controls rather than editing the generated samples.
The same curve reuses cached results for matching stroke and sampling settings.
Replacing retained geometry preserves the current reveal fraction. Release
retained handles when finished, or dispose their runtime.

For C# animation, reserve a `MoldGeometryStore` and `MoldStrokePool` with
`ReserveGeometry` and `PrepareStrokes`. Edit shared controls with `TryUpdateCurve`,
`TryUpdateBezier`, or `TryUpdateCatmullRom`; the runtime refreshes affected instances.
Fixed and adaptive sampling, topology changes within capacity, and instance reuse
are supported without managed allocations after preparation. See [the storage API](geometry-storage.md).

`MoldStrokeInstance.DistanceMode` defaults to **CurrentLengths**. **RestLengths**
retains reference metrics until topology changes or current-distance updates resume.
The low-level GPU renderer exposes explicit distance recalculation.

GDScript continues to use `MoldCurveStream` with fixed sampling and packed-array
updates. Its allocation characteristics differ from the C# reserved API.

Curve and polyline built-in colors accept **Single** and **DualDirectional**. DualDirectional follows local path distance: the first endpoint uses the primary color and the last endpoint uses the secondary color. Curve distance is approximated by its sampled polyline. Direction and gradient-space settings do not affect paths and are hidden in their Inspectors. Closed paths include the closing segment and have a primary/secondary color seam at the first point. Reveal keeps the full-path gradient rather than stretching it over the visible portion. Point/profile colors continue to multiply the style color.

Profiles use ordered normalized-parameter keys with color and positive width multipliers. Adaptive retained baking includes every profile key, even on straight spans. Fixed sampling interpolates the profile at its fixed samples. Profile keys remain available through the runtime API. Authoring components/resources bake per-point colors and thickness multipliers into one profile. Rendered thickness is the shared stroke width multiplied by the interpolated point thickness (default `1`). Color-only and thickness-only edits invalidate the cached stroke.

## Authoring

The point Inspector keeps coordinates, color, and thickness together. Bézier and Hermite show handle Mode; NURBS shows Weight. Other families omit those fields. In point-edit mode, anchors use filled red circles, tangent handles use filled blue squares, and the selected marker is yellow.

In polygon, polyline, and curve Inspectors, adding a point offsets it one local X unit from the last point, preserving Y and Z: left for polygons, right for polylines and curves. Occupied positions are skipped; very large coordinates use a larger representable step. An empty list starts at the origin. Quadratic additions keep their control pairs and explicit closing endpoint.

Bezier and Hermite controls expose **Free**, **Aligned**, **Mirrored**, and **Auto** handle modes. Aligned preserves the opposite arm's length; Mirrored also matches its length. Auto derives tangents from neighboring anchors. Dragging an Auto arm makes it Free. Quadratic, Catmull–Rom, B-spline, NURBS, and linear paths expose their native control points; NURBS weights and spline knot vectors are Inspector fields.

Select a control, then use the axis or plane move handles. Undo/redo and cancellation restore both paired arms and their mode. Zero-length arms coincide with their anchor and have no separate scene marker. Set their offsets through the control API, or select Auto mode with suitable neighboring anchors to generate handles; offset fields are hidden in the custom Inspector. Open curves hide their unused first incoming and last outgoing markers.

Add `MoldCurve3D`, assign its `Curve`/`curve` resource, and use **Add Point** to create an initialized point record. Positions, colors, handle modes, and weights remain editable inline. Quadratic curves use **Add Segment** and paired removal to retain their alternating control layout and closing endpoint. Adding/removing spline controls regenerates count-dependent knots and clamps degree when necessary; one Undo restores the previous controls and spline settings. Resources support shared edits and **Make Unique Now** copies the root and its owned point values. Root APIs use PascalCase in C# and snake_case in GDScript; dictionary point keys always use snake_case. Polyline resources expose straight segments only; select Catmull–Rom on a Curve resource.

C# retained example:

```csharp
var curve = MoldGeometry.Bezier(new[] {
    new MoldBezierKnot(new Vector3(-1, 0, 0), outOffset: new Vector3(.5f, 1, 0)),
    new MoldBezierKnot(new Vector3(1, 0, 0), inOffset: new Vector3(-.5f, 1, 0))
});
var context = MoldRuntime.For(this);
var handle = context.Create(curve, new MoldStroke(.08f),
    sampling: MoldCurveSampling.Adaptive(.002f));
handle.SetReveal(.6f);
var position = curve.BakeDistanceTable().EvaluateAtDistance(.5f);
// Later: handle.SetCurve(curve.CloneWithKnot(...)); handle.Release();
```

GDScript retained example:

```gdscript
var curve := MoldCurve.bezier([
    MoldBezierKnot.new(Vector3(-1,0,0), Vector3.ZERO, Vector3(.5,1,0)),
    MoldBezierKnot.new(Vector3(1,0,0), Vector3(-.5,1,0))
])
var context := MoldRuntime.for_node(self)
var handle := context.create_curve(curve, MoldStroke.new(.08))
handle.set_reveal(.6)
var stream := context.create_curve_stream(curve, MoldStroke.new(.08), MoldCurveSampling.fixed(32))
stream.configure(MoldStyle.transparent(Color.WHITE))
# UpdateBezier packed data is position, incoming, outgoing per knot.
stream.update_bezier_knots(PackedFloat32Array([-1,0,0, 0,0,0, .5,1,0, 1,0,0, -.5,1,0, 0,0,0]))
# Later: stream.dispose(); handle.release()
```

Immediate C# frames expose `Curve`; the GDScript recorder exposes `curve(token, curve, stroke, sampling)` with the same generation token as its other commands.

## Point colors

- Authored points default to white, preserving existing appearances. Point color multiplies the Single or Along Path DualDirectional style, as it does for polylines.
- For Bézier, Hermite, Catmull–Rom, and linear curves, colors belong to on-curve anchors. Blend adjacent anchor colors by distance traveled within that span. Tangent offsets affect geometry only; they do not introduce color stops. This avoids color overshoot from geometric tangents.
- For quadratic Bézier curves, every native control can carry color. Blend the three colors with the quadratic Bernstein basis. The middle control influences the result but is not a color stop on the curve.
- For B-splines, use the normalized spline basis to blend control colors. For NURBS, include the rational weights in that same blend. Off-curve controls influence color without claiming the curve passes through their colors. Clamped endpoints retain endpoint colors.
- The curve’s **Color Interpolation** field selects Linear RGB or OKLab for point colors, independently of the style gradient interpolation; alpha blends linearly. Preserve HDR values. Periodic paths wrap their point colors; explicitly duplicated closing anchors share the first anchor's color and display its read-only color swatch.


Color evaluation follows the sampling settings. Fixed sampling evaluates the profile at each fixed sample; adaptive sampling also resolves color variation so straight geometry does not discard nonlinear color influences. Adaptive OKLab profiles retain at least 16 color samples per span because decoding to rendered RGB is nonlinear even on straight geometry. Default white colors with unit thickness bypass profile generation.

New authored curve points default to Auto handle mode. Incoming/outgoing offset fields are hidden in the Inspector; scene handles still support manual editing. Fixed curve subdivisions use a numeric field, defaulting to 8 with a minimum of 1 and a maximum of 65,536. Adaptive mode shows tolerance instead. Straight polylines have no subdivision setting.

## Evaluate positions and tangents

Polyline and curve nodes expose `Evaluate(t)` and `EvaluateWorld(t)` (GDScript: `evaluate(t)` and `evaluate_world(t)`). The parameter is clamped to [0, 1]; it is not normalized distance. Closed paths include their closing span and return to the start at 1. Evaluation follows the mathematical centerline, independently of subdivision/adaptive settings, reveal, stroke width, and visual deformation.

Call `GetGeometry()` / `get_geometry()` once and keep that local geometry
snapshot when taking many samples. Nodes in the scene tree invalidate their
cached geometry through resource change signals. Reacquire the snapshot after
edits. For a standalone resource, call `ToMoldPolyline()` / `to_polyline()` once
and retain the result instead of converting it for every sample.

C# polylines evaluate linear segments directly, including on the first query. `GetCurve()` returns the original source only for curve-generated polylines; use `MoldGeometry.CurveFromPolyline` for an explicit allocating conversion. GDScript `get_curve()` retains its cached-evaluator behavior. Baked paths evaluate their original mathematical curve independently of render sampling.

C# position and tangent example:

```csharp
var path = pathNode.GetGeometry();
Vector3 position = path.Evaluate(0.5f);
if (path.TryEvaluateTangent(0.5f, out Vector3 tangent)) { /* use tangent */ }
var table = path.BakeDistanceTable(); // Build once, reuse until geometry changes.
Vector3 atDistance = table.EvaluateAtDistance(2.0f);
```

Nodes also expose `TryEvaluateWorldTangent`; this transforms the derivative with scale before normalizing. C# tangent methods return false for degenerate tangents. GDScript uses `evaluate_tangent` and `evaluate_world_tangent`, returning zero for degenerate tangents. The optional `incoming` argument selects the incoming side at span boundaries; outgoing is the default.

Distance tables use local units and approximate arc length with their own tolerance (default 0.001). Distances clamp to the endpoints, including closed paths; callers can wrap explicitly. Nonuniform object scale means local distances do not correspond to constant world-space speed. Tables must be rebuilt after path edits. C# reusable tables expose `IsCurrent` and `TryBuild`; stale queries are rejected.

## Point thickness

The point Inspector's **T** field controls a positive thickness multiplier. Bézier, Hermite, Catmull–Rom, and linear anchors blend thickness by traveled distance within each span, independently of tangent handles. Quadratic Bézier, B-spline, and NURBS controls blend thickness with their native basis (including NURBS weights), so off-curve controls influence width without being exact width stops. Thickness never uses color-space conversion.

Adaptive sampling resolves nonlinear thickness variation even on straight centerlines; fixed sampling uses the requested subdivisions. Closed paths wrap widths, and a duplicated quadratic closing endpoint shares the first point's thickness, shown read-only in the Inspector. Zero-width tips remain unsupported. C# callers use `MoldCurveDefinition.BakeProfile`. GDScript callers pass explicit colors, width multipliers, and NURBS weights to `MoldCurveProfile.bake_from_controls`.

## Dashed paths

Retained curves and polylines support local arc-length dashes with real caps and joins. See [Dashed paths](dashed-paths.md) for APIs, closed-loop fitting, authoring settings, and GPU streaming.

## Catmull–Rom streaming and batched sampling

In C#, use `geometry.TryUpdateCatmullRom(curve, positions)` to edit shared controls without constructing another curve. Prepared instances refresh automatically. GDScript continues to use `stream.update_catmull_rom_points(positions)` with its fixed-layout stream. Invalid controls are rejected before committing geometry.

`MoldCurveSampler` exposes the same curve/control updates without owning a GPU
renderer. C# `CopyPointsTo(destination, startIndex)` copies into a caller-owned
buffer without allocating. Combine samplers into one buffer with separate
`MoldGpuPolylineRange` entries to retain batched rendering. GDScript returns the
packed destination from `copy_points_to`; assign that return value. Geometry and
sampling live in Curve; Polyline and its GPU renderer accept explicit samples.
