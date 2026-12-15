# Procedural pencil

Choose Pencil in a node's Style to add texture-free graphite to strokes,
2D shapes, polygons, and 3D surfaces. You can keep the style's colors, gradient,
blend mode, emission, and geometry while adjusting the marks.

Open the [GDScript gallery](../examples/mold_paint_and_pencil/mold_paint_and_pencil.tscn)
or [C# gallery](https://github.com/dklassic/MoldGodot/blob/v1.0.0/ports/csharp/examples/mold_paint_and_pencil/mold_paint_and_pencil.tscn).
It contains editable examples of both appearances, from thin strokes to shaded
volumes. Select a sample to explore its settings in the Inspector. The pattern
is calculated in the shader, so you do not need brush, paper, or noise textures.

## Editor authoring

Add a `MoldPrimitive3D`, `MoldPolygon3D`, `MoldPolyline3D`, or
`MoldCurve3D` and expand **Style** in the Inspector. Select **Pencil** under
**Appearance**, then choose a preset. Selecting a preset applies it immediately;
**Apply Preset** restores it after manual edits. Shared Style resources remain
shared, so make the resource unique before changing only one component.

**Automatic Length** uses the authored local path length. Disable it to enter
`Length` directly. DiscRims use their full centerline circumference, including
clipped arcs, while polygon outlines use their closed path length. Transform
scaling stretches scratches rather than changing the resolved length.

For polygons, **Appearance Mode** selects Fill, Outline, or Fill And Outline.
Outline Width defaults to `0.08` and has a minimum of `0.001`. A Fill And Outline
polygon uses one authored appearance but submits separate fill and closed-path
outline geometry. Polygon Custom Material authoring is not supported.

## Runtime setup

Take a snapshot of `MoldStyleResource` and attach it to a built-in style.
Appearance fields live directly on Style; preset application keeps that root identity.
A snapshot is a fixed copy of the settings: later resource edits do not change
it. Take another snapshot and update the handle's style when settings change.
Mold chooses the shader for the geometry and resolves Automatic Length.

### GDScript

```gdscript
var appearance := MoldStyleResource.new()
appearance.apply_pencil_preset(MoldPencilSettings.Preset.SOFT_GRAPHITE)
appearance.pencil_paper_seed = 7.0
appearance.pencil_paper_scale = 18.0
appearance.pencil_pressure = 0.8

var style := MoldStyle.transparent(Color(0.14, 0.14, 0.14)) \
	.with_appearance(appearance.snapshot())
var handle := mold.create_polyline(
	path, style, null, MoldPolylineBackend.Mode.AUTO
)

# Replace the immutable snapshot without rebuilding the path.
appearance.pencil_pressure = 1.0
style = style.with_appearance(appearance.snapshot())
handle.set_style(style)
```

### C#

```csharp
var appearance = new MoldStyleResource();
appearance.ApplyPencilPreset(MoldPencilSettings.Preset.SoftGraphite);
appearance.PencilPaperSeed = 7;
appearance.PencilPaperScale = 18;
appearance.PencilPressure = .8f;

var style = MoldStyle.Transparent(new Color(.14f, .14f, .14f))
    .WithAppearance(appearance.Snapshot());
var handle = mold.Create(path, style, backend: MoldPolylineBackend.Auto);

// Replace the immutable snapshot without rebuilding the path.
appearance.PencilPressure = 1;
style = style.WithAppearance(appearance.Snapshot());
handle.SetStyle(style);
```

Matching appearances share materials within a world. Settings such as seeds,
grain scales, and resolved automatic lengths belong to the material, so differing
values can separate otherwise matching shapes into different batches.

## Explicit materials

`MoldPencil.create_material` / `MoldPencil.CreateMaterial` creates a
`ShaderMaterial` for code that uses Mold's custom-material contract. Explicit
materials use the supplied `Length`; Automatic Length belongs to built-in style
appearances.

```gdscript
var settings := MoldPencil.preset(MoldPencilSettings.Preset.SOFT_GRAPHITE)
settings.paper_seed = 7.0
settings.paper_scale = 18.0
settings.pressure = 0.8

var material := MoldPencil.create_material(
	settings,
	MoldPencil.Target.STROKE,
	MoldStyle.BlendMode.TRANSPARENT
)
var material_handle := mold.register_material(material)
var style := MoldStyle.custom(material_handle, Color(0.14, 0.14, 0.14))
var handle := mold.create_polyline(
	path, style, null, MoldPolylineBackend.Mode.CPU
)
```

```csharp
var settings = MoldPencil.Preset(MoldPencilSettings.Preset.SoftGraphite);
settings.PaperSeed = 7;
settings.PaperScale = 18;
settings.Pressure = .8f;

var material = MoldPencil.CreateMaterial(
    settings, MoldPencil.Target.Stroke, MoldStyle.BlendMode.Transparent);
var materialHandle = mold.RegisterMaterial(material);
var style = MoldStyle.Custom(materialHandle, new Color(.14f, .14f, .14f));
var handle = mold.Create(path, style, backend: MoldPolylineBackend.CPU);
```

Select `GPU_POLYLINE` / `GpuPolyline` only for a GPU-polyline submission.
That shader implements the GPU stream contract and cannot render the CPU mesh.
For an explicit custom material, choose the target and backend together after
checking `MoldGpuPolylineRenderer.is_supported()` / `IsSupported`. Built-in
appearances can use `AUTO` / `Auto` and let Mold select the fallback.

`SURFACE` / `Surface` selects the 3D surface shader. Its blend mode remains an
explicit argument and defaults to Transparent; use Opaque with depth writes and
back-face culling for solid closed volumes when appropriate. `CPU_POLYGON` and
`GPU_POLYGON` select the polygon shader contract. A registered material handle
is scoped to its Mold world, which retains the material until that world shuts
down. Register an immutable material once and reuse its handle. To change its
settings, create and register a replacement and update the style.

## Recipes and controls

Start with Hard Pencil, Soft Graphite, Side Shading, Hatching, Crosshatching, or
Smudged Graphite. A preset fills in the controls below; you can then adjust
pressure, paper grain, and hatch density to suit the drawing.

## Pressure

`Pressure` controls paper contact and opacity together. Higher pressure fills
more paper pits and darkens graphite. `Softness`, `Roughness`, `Taper`, and
`Side` control the tip profile; `Smudge` creates broader, softer coverage. For
pressure varying along a path:

```gdscript
var points: Array[MoldPolylinePoint] = [
	MoldPencil.point(Vector3(-2, 0, 0), 0.15, Color.WHITE),
	MoldPencil.point(Vector3(0, 0.2, 0), 0.5, Color.WHITE),
	MoldPencil.point(Vector3(2, 0, 0), 1.0, Color.WHITE),
]
var path := MoldPolyline.new(points, 0.3)
```

```csharp
var points = new[]
{
    MoldPencil.Point(new Vector3(-2, 0, 0), .15f, Colors.White),
    MoldPencil.Point(new Vector3(0, .2f, 0), .5f, Colors.White),
    MoldPencil.Point(new Vector3(2, 0, 0), 1, Colors.White),
};
var path = MoldGeometry.Polyline(points, .3f);
```

The helper clamps finite pressure to `0..1`, multiplies the supplied point
color's alpha by pressure, and maps point thickness from `0.15` to `1`. The
shader uses raw point alpha for paper contact. Style alpha still controls final
opacity separately, so it can fade the stroke without changing contact.

## Shared paper

`Paper Origin`, `Paper U`, and `Paper V` describe a shared plane in rendered
world space. Resolution normalizes U and orthogonalizes and normalizes V; the
axes must be finite, nonzero, and nonparallel. Use the same frame, Paper Seed,
and Paper Scale for every stroke on one sheet. Overlapping marks then encounter
the same paper grain even when their paths have different local origins. Moving
a stroke across a fixed frame exposes new grain; move the frame with the sheet
if the sheet itself moves.

Seed controls stroke scratches and hatch irregularity independently of Paper
Seed. Length sets longitudinal scratch density; keep a manual value proportional
to path length. Hatching adds analytic parallel marks. Crosshatch progressively
adds two other directions as pressure rises. Hatch Scale controls density and
Angle is measured in radians in the paper plane. Grain and hatching fade toward
average coverage below the pixel footprint instead of flickering.

Hatching controls stay available at zero, so you can configure a pattern before blending it in.

## Sketch lines

```gdscript
var sketches := MoldPencil.sketch_paths(points, 0.05, 4, 0.04, 29)
for sketch in sketches:
	mold.create_polyline(sketch, style)
```

```csharp
foreach (var sketch in MoldPencil.SketchPaths(
             points, .05f, copies: 4, jitter: .04f, seed: 29))
    mold.Create(sketch, style);
```

This generates separate paths with smooth offsets in local XY. The same seed
and inputs reproduce the same paths. It preserves endpoint positions, point color, and thickness.
Keep and reuse the returned paths. More copies add geometry and overdraw; this
is not a time-varying or fragment-only effect. Use a sufficiently sampled flat
path for visible wobble; the helper does not construct arbitrary 3D path frames.

## Shaded volumes

Surface mode blends three object-space projections. Pressure controls graphite
density without directional lighting, and Surface Scale sets object-space mark
frequency: larger values produce denser, smaller marks. Marks stay attached
during object motion and stretch with object scaling.
Paper Color fills the area not covered by graphite; alpha zero leaves only
graphite without a paper tint. Use Transparent for partial opacity or Dither for
stippled coverage; Opaque uses its normal coverage cutoff. Style alpha still
applies through the selected blend mode.

## Rendering behavior and limits

Pressure, grain, hatch, smudge, and seed settings remain available on surfaces.
Planar tip-profile and paper-frame settings do not change surface shading.
Projection transitions can mix hatch directions. Smudging approximates a soft
deposited mark; it does not blur existing framebuffer content. Overlapping alpha
blends do not simulate persistent graphite buildup, erasing, or redistribution.
