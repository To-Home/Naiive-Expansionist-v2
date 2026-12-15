# Dashed polylines and curves

Retained paths support local arc-length dashes. CPU paths insert dash boundaries into the sampled centerline before tessellation; GPU paths clip intervals in the vertex shader. Unequal segment lengths and additional collinear points do not restart or stretch the pattern. Dashes crossing an original vertex retain its join; dash boundaries get real caps.

```csharp
var dashed = path.WithDash(MoldDash.Length(0.2f, 0.12f));
// Or change an existing polyline/curve handle:
handle.SetDash(MoldDash.FixedCount(8, 0.4f));
handle.SetDash(default); // solid again
```

For curves, either call `WithDash` on `curve.ToPolyline(...)` or call `SetDash` on the retained curve handle. `SetCurve`, `SetStroke`, `SetCurveSampling`, and polyline point edits preserve the pattern. Supplying a replacement path through `SetPolyline` uses that replacement's pattern. Reveal is preserved across geometry and dash changes.

GDScript uses `path.with_dash(MoldDash.length(0.2, 0.12))` and `handle.set_dash(...)`; `null` or `MoldDash.new()` disables dashes. Both language ports expose **Dashes** on polyline/curve resources. The same retained geometry is used by planar UI paths.

Enable dashes to reveal their settings. Fixed Count shows Count; Length mode shows Length and Snap. Spacing and Offset remain available in either mode, with spacing units determined by the mode. Closed solid paths hide Cap; dashed paths expose it. Hidden values are preserved when switching modes.

## Pattern and cap rules

- Length mode measures dash body length and gap in local units along the sampled centerline. Fixed-count spacing is a gap fraction from 0 to 1. Object transforms scale the geometry and dashes together; equal world-space or pixel-space lengths under nonuniform scale/perspective are not promised.
- Open fixed-count paths fit complete first and last bodies at zero offset. Length mode preserves the existing Off, Tiling, and EndToEnd fitting conventions.
- Closed fixed-count paths use exactly that many periods. Closed Tiling and EndToEnd fit an integer number of periods and center a dash at the seam at zero offset. Closed Off preserves the requested period and can have a shortened or uneven seam interval. Seam-crossing visible pieces are joined, without duplicate caps.
- Offset is measured in periods, including negative offsets. Integer offsets repeat the same pattern. Positive offsets move the pattern toward the path start.
- Normal dashes use the path's Butt, Square, or Round cap. Rounded dashes select Round. Cap geometry extends beyond the body interval by half the local stroke width for Square/Round, so a gap shorter than the width can close visually. Width does not change the dash period.
- Zero gap renders a continuous path. Fixed-count spacing of one renders nothing. Degenerate curve samples do not restart phase. Excessive patterns are rejected before mesh generation (65,536 run budget, including boundary allowance).
- Gradient, point attributes, paint/pencil progress, and reveal retain full-path coordinates. Reveal cuts the existing pattern; it does not refit it or add a new moving round cap. Closed gradients retain their original color seam.
- Curves use their rendered sampled centerline. Increase subdivisions or use adaptive sampling for tight curvature and small dashes; this is an approximation to mathematical arc length.

## Backend and performance

`Auto` supports dashed paths on the procedural GPU backend, including billboard geometry. Explicit CPU paths and UI use cached split meshes. The same path-distance pattern drives both implementations.

GPU dashes reserve 36 vertices for each possible visible piece of each original segment. The vertex shader clips body intervals before extrusion, interpolates point color and width, trims adjacent joins, and emits real caps. Every range has its own total length and closed-seam rules. Segment records are 48 bytes (three RGBA32F texels): indices; flags/start/end/total distance; previous/next metric lengths, closed flag, reserved. Custom shaders that read segment records directly must adopt this layout; shaders using Mold's shared include inherit it.

```csharp
stream.SetDash(MoldDash.Length(.2f, .12f, offset: phase));
// A prepared C# stroke instance reports capacity/validation failures:
var result = instance.TrySetDash(MoldDash.FixedCount(8, .4f, offset: phase));
```

GDScript uses `set_dash(...)`. Changing only phase preserves point/segment buffers and carrier topology; it updates shader uniforms. Retained `WithDash` variants share a geometry-source identity, so `handle.SetDash` also avoids point uploads while on the GPU backend. Direct `SetData` and point updates invalidate that identity.

`UpdatePoints` preserves rest distances and slot counts. `RecalculateDistances` refreshes distances and may resize the carrier if a segment needs more slots. Prepared C# stroke instances and GDScript curve streams follow their CurrentLengths or RestLengths setting. Changing count or spacing can likewise resize the carrier. Slots are sized conservatively from the longest segment in periods, so highly uneven sampling can increase vertex work; subdivide unusually long segments or split large streams. Patterns retain the 65,536 run budget and GPU dash carriers have a 16,777,216 vertex budget. Dense patterns are rejected rather than silently dropping dashes.

Explicit CPU phase changes regenerate split geometry. Chevron patterns and nonzero modifiers remain unsupported for paths; existing shape dash behavior is unchanged. Dashes are measured along the sampled local centerline, not in screen pixels.

## Verification

Curve suites test irregular point spacing, global progress, corner retention, closed seams, phase wrapping, boundary color/width, round caps, empty/solid patterns, preserved curve evaluation, and geometry budgets. Unity rendering tests also count visible dashes, compare coarse/refined paths, check reveal preservation, and verify an all-gap path renders nothing.

Godot renderer fixtures `dashed`, `dashed_closed`, `dashed_billboard`, `dashed_curve`, and `dashed_reveal` compare GPU paths against explicitly CPU-rendered paths with additional interior points. These run through `tools/run_gpu_polyline_tests.py` alongside the solid GPU regression cases.

GPU regressions cover phase updates, stable rest-length carriers, refreshed distance metrics, fixed-count/end-to-end/unsnapped closed fitting, zero-gap cap behavior, and CPU/GPU render parity across joins and caps.
