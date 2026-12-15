# Reserved C# geometry

`MoldPolyline` and `MoldCurve` are value handles. Runtime geometry lives in an explicitly reserved `MoldGeometryStore`; copying a handle shares its geometry and lifetime. Curve kinds use one flat compiler rather than a class hierarchy.

## Creation and editing

Reserve storage and drawing instances during setup:

```csharp
var runtime = MoldRuntime.CreateInstance(this);
var geometry = runtime.ReserveGeometry(new MoldGeometryCapacity(
    PolylineSlots: 32, CurveSlots: 16,
    PointsPerPolyline: 256, RenderPointsPerPolyline: 4096,
    ControlsPerCurve: 32, SpansPerCurve: 64, MaxDegree: 3));
var strokes = runtime.PrepareStrokes(32, pointsPerStroke: 512,
    dashSlotsPerSegment: 8, style: MoldStyle.Opaque(Colors.White));

Span<MoldBezierKnot> knots = stackalloc MoldBezierKnot[2];
knots[0] = new(Vector3.Zero, outOffset: Vector3.Up);
knots[1] = new(Vector3.Right, inOffset: Vector3.Up);
if (geometry.TryCreateBezier(knots, out var curve) != MoldGeometryResult.Success)
    throw new InvalidOperationException("Curve capacity exhausted.");
if (strokes.TryCreate(curve, out var instance,
    new MoldStroke(.05f), MoldCurveSampling.Adaptive(.002f)) != MoldGeometryResult.Success)
    throw new InvalidOperationException("Stroke capacity exhausted.");

// Each frame: caller-owned buffers, shared geometry, existing drawing instance.
knots[1] = knots[1].WithPosition(new Vector3(2, 0, 0));
var result = geometry.TryUpdateBezier(curve, knots);
// The runtime refreshes samples, bounds and GPU buffers on its next sync.

instance.TryRelease();
geometry.TryRelease(curve);
runtime.Dispose();
```

Check results in application code. `TryCreateCurve` / `TryUpdateCurve` accept `ReadOnlySpan<MoldCurveVertex>` for all seven kinds. Bezier vertices use relative `In`/`Out` offsets; Hermite vertices use incoming/outgoing derivatives; NURBS vertices use positive weights. Spline knot vectors are separate input spans. `TryCreatePolyline` / `TryUpdatePolyline` accept point spans.

Storage uses fixed-capacity slots, with one flat compiled-control buffer per curve slot. This trades unused reserved space for deterministic reuse and avoids allocator fragmentation. Input spans are copied synchronously. No borrowed caller buffers survive the call. There is no automatic growth; use another explicitly sized store or pool when a larger capacity is required.

## Lifetime and sharing

- Equality compares geometry identity, generation and (for polylines) the value stroke/dash descriptor. Use `IsValid`, not null checks or `ReferenceEquals`.
- Edits increment revisions. Retained mesh keys capture the revision; prepared instances refresh when geometry or profile revisions change.
- Releasing an attached geometry returns `InUse`. Release its drawing instances and dependent baked paths first.
- Recycled slots receive a new generation. Old copied handles never address the new geometry.
- Disposing a store invalidates its handles. Dispose drawing instances before their geometry owner; disposing the runtime performs ordered cleanup for its own pools/stores.
- Read-only `MoldBuffer<T>` views must not survive edits/release. Prefer their `.Span` or direct concrete enumeration; enumeration through collection interfaces can box.
- Mutation and scratch workspaces are single-threaded and non-reentrant.

`WithDash` and `WithStroke` copy value descriptors without allocating geometry. Projection changes require new geometry. `CloneWithPoint`, `CloneWithControl`, `CloneWithKnot`, `CloneWithWeight`, and `CloneWithInsertedKnot` are explicitly allocating authoring operations.

## Sampling and distances

`curve.TrySample(destination, out written, sampling, workspace)` writes into caller storage. Fixed sampling needs no workspace. Adaptive sampling requires a `MoldCurveWorkspace` reserved with a sufficient depth; it reports insufficient capacity or unmet tolerance instead of growing or accepting an inaccurate result. On failure `written` is zero and destination contents are unspecified.

`new MoldCurveDistanceTable(capacity)` reserves a reusable table. Use `TryBuild(curve, workspace)` after edits. `IsCurrent` becomes false after an edit or release, and stale distance queries fail. Plain polylines use exact segment lengths through `TryBuild(polyline)`; evaluation does not lazily construct a curve.

`MoldCurveProfile(capacity).TrySetKeys(keys)` reuses profile storage and increments a separate profile revision. Geometry edits and distance queries do not depend on profile revisions.

## Prepared drawing and immediate geometry

`PrepareStrokes` reserves GPU point/segment textures, carrier meshes, materials and instance slots. Point counts and topology can change within capacity without rebuilding the carrier. Unused carrier vertices collapse in the shader. Dash capacity is the maximum number of 36-vertex dash slots per segment, not the total number of dashes along a path. Insufficient sample or dash capacity is reported; a failed refresh keeps the previous uploaded geometry and exposes `instance.LastResult`.

Prepared pools use the built-in Single/DualDirectional styles selected during preparation. Arbitrary material/backend changes and custom materials use the general retained API, outside the zero-allocation contract. Pool geometry refresh is automatic. Passing an authored `curve.ToPolyline()` path imports its curve and profile binding into the pool’s reserved bake storage; creation returns `InsufficientCapacity` if that sampling does not fit. The authored snapshot remains unchanged. `MoldStrokeInstance.DistanceMode` chooses current or rest distances; topology changes reset rest distances. For multi-path batching, `MoldCurveSampler` remains an adapter over the same geometry store/compiler.

Call `PrepareImmediateStrokes` before using the span overloads:

```csharp
runtime.PrepareImmediateStrokes(64, pointsPerStroke: 256, controlsPerCurve: 16);
using var frame = runtime.BeginImmediate();
var result = frame.Polyline(points, new MoldStroke(.05f));
var curveResult = frame.Bezier(knots, sampling: MoldCurveSampling.Fixed(8));
```

Immediate geometry is copied into reserved frame storage and released at the next `BeginImmediate`. The frame's style/material configuration must match the prepared configuration; color and other uniform changes remain available. Do not create a new material or input array in the drawing loop.

## Allocation boundary

The verified zero-managed-allocation path includes successful reserved create/edit/evaluate/sample/bake/release cycles, prepared GPU instance reuse, topology changes, and immediate span submission after setup. Explicit reservation, shader preparation and deliberate growth are allocating operations. Godot native allocations are separate from managed GC measurements.

CPU tessellation now reuses direction, distance, dash-run and vertex buffers; its reserved builder is covered by a zero-allocation test. General CPU mesh-cache misses and Godot mesh creation/upload, UI/authoring conversion, and allocating snapshot helpers remain outside the end-to-end contract. Use `MoldGeometry.Polyline`, `MoldGeometry.Bezier`, etc. for convenient authoring snapshots; `ToPolyline` and `BakeDistanceTable` remain allocating convenience operations. Editor resources use these helpers. Prepared runtime code uses the `Try` APIs instead.

GDScript retains its reference-based authoring/stream API and packed-array semantics. It does not claim the C# managed-allocation guarantee. The shared GPU shader accepts both ordinary streams and prepared C# carriers.
