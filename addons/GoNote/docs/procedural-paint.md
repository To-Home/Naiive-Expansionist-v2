# Procedural paint

Choose Paint in a node's Style to add texture-free pigment to strokes,
2D shapes, polygons, and 3D surfaces. You can keep the style's colors, gradient,
blend mode, emission, and geometry while adjusting the marks.

Open the [GDScript gallery](../examples/mold_paint_and_pencil/mold_paint_and_pencil.tscn)
or [C# gallery](https://github.com/dklassic/MoldGodot/blob/v1.0.0/ports/csharp/examples/mold_paint_and_pencil/mold_paint_and_pencil.tscn).
It contains editable examples of both appearances, from thin strokes to shaded
volumes. Select a sample to explore its settings in the Inspector. The pattern
is calculated in the shader, so you do not need brush, paper, or noise textures.

## Editor authoring

Add a `MoldPrimitive3D`, `MoldPolygon3D`, `MoldPolyline3D`, or
`MoldCurve3D` and expand **Style** in the Inspector. Select **Paint** under
**Appearance**, then choose a preset. Selecting a preset applies it immediately;
**Apply Preset** restores it after manual edits. Shared Style resources remain
shared, so make the resource unique before changing only one component.

**Automatic Length** uses the authored local path length. Disable it to enter
`Length` directly. DiscRims use their full centerline circumference, including
clipped arcs, while polygon outlines use their closed path length. Transform
scaling stretches the pattern rather than changing its resolved length.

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
appearance.apply_paint_preset(MoldPaintSettings.Preset.DRY_BRUSH)
appearance.paint_seed = 42.0
appearance.paint_bristles = 36.0

var style := MoldStyle.transparent(Color(0.2, 0.4, 0.65)) \
	.with_appearance(appearance.snapshot())
var handle := mold.create_polyline(
	path, style, null, MoldPolylineBackend.Mode.AUTO
)

# Replace the immutable snapshot without rebuilding the path.
appearance.paint_dryness = 0.9
style = style.with_appearance(appearance.snapshot())
handle.set_style(style)
```

### C#

```csharp
var appearance = new MoldStyleResource();
appearance.ApplyPaintPreset(MoldPaintSettings.Preset.DryBrush);
appearance.PaintSeed = 42;
appearance.PaintBristles = 36;

var style = MoldStyle.Transparent(new Color(.2f, .4f, .65f))
    .WithAppearance(appearance.Snapshot());
var handle = mold.Create(path, style, backend: MoldPolylineBackend.Auto);

// Replace the immutable snapshot without rebuilding the path.
appearance.PaintDryness = .9f;
style = style.WithAppearance(appearance.Snapshot());
handle.SetStyle(style);
```

Matching appearances share materials within a world. Settings such as seeds,
grain scales, and resolved automatic lengths belong to the material, so differing
values can separate otherwise matching shapes into different batches.

## Explicit materials

`MoldPaint.create_material` / `MoldPaint.CreateMaterial` creates a
`ShaderMaterial` for code that uses Mold's custom-material contract. Explicit
materials use the supplied `Length`; Automatic Length belongs to built-in style
appearances.

```gdscript
var settings := MoldPaint.preset(MoldPaintSettings.Preset.DRY_BRUSH)
settings.seed = 42.0
settings.length = 5.0
settings.bristles = 36.0

var material := MoldPaint.create_material(
	settings,
	MoldPaint.Target.STROKE,
	MoldStyle.BlendMode.TRANSPARENT
)
var material_handle := mold.register_material(material)
var style := MoldStyle.custom(material_handle, Color(0.2, 0.4, 0.65))
var handle := mold.create_polyline(
	path, style, null, MoldPolylineBackend.Mode.CPU
)
```

```csharp
var settings = MoldPaint.Preset(MoldPaintSettings.Preset.DryBrush);
settings.Seed = 42;
settings.Length = 5;
settings.Bristles = 36;

var material = MoldPaint.CreateMaterial(
    settings, MoldPaint.Target.Stroke, MoldStyle.BlendMode.Transparent);
var materialHandle = mold.RegisterMaterial(material);
var style = MoldStyle.Custom(materialHandle, new Color(.2f, .4f, .65f));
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

- **Ragged:** uneven edges and pressure modulation with dense pigment.
- **Dry Brush:** correlated longitudinal bristles with missing pigment.
- **Ink:** strong pressure taper and a loaded start fading toward the tail.
- **Acrylic:** dense pigment, color variation, and mild ridge highlights.
- **Watercolor:** translucent mottling and darker pigment near stroke edges.
- **Impasto:** pronounced bristle ridge shading and pigment variation.

`Roughness`, `Dryness`, `Taper`, `Loading`, `Pigment`, `Wash`, and `Ridge`
control these independently. `Length` controls grain along a stroke and
`Bristles` controls it across the stroke. Keep a manual Length proportional to
the authored path length for consistent density, and keep seeds fixed to attach
the appearance to geometry. Per-point thickness and tint continue to work.

The surface shader blends object-space projections of overlapping short brush
marks. `Surface Scale` controls mark density and `Surface Direction` their
predominant angle in radians. The surface is unlit; Ridge adds local mark
contrast without a directional light or normal map. Surface mode uses Seed,
Bristles, Pigment, Wash, Ridge, and the surface controls. Stroke-only edge,
taper, loading, length, and dryness controls do not cut holes in volumes.
Filled planar shapes expose the same mapping values as `Fill Scale` and
`Fill Direction`; they keep the shape's existing UV mask and silhouette.

## Rendering behavior and limits

The shader calculates paint from numbers, without sampling a brush texture. Shapes using Standard appearance skip those paint calculations. Shape masks, deformation, native instancing, indexed culling,
LOD clipping, line AA, point colors, reveal, gradients, and the existing OIT
layouts are retained. CPU and GPU paths can still differ slightly at joins.

Stroke masks erode within submitted geometry and never expand its bounds or
silhouette. Existing joins and caps bound the marks. Tight bends can compress
across-stroke coordinates. GPU point updates preserve rest-length progress, so
deformation may stretch grain. Noise and bristles fade toward average coverage
at small pixel footprints to reduce shimmer.

Editor previews size stroke anti-aliasing to the viewport that is drawing them.
Changing the editor camera, splitting the 3D view, or resizing a viewport does
not require updating material parameters.

Watercolor is a stylized wash, not a fluid or pigment-mixing simulation.
Impasto uses ridge contrast rather than displaced geometry. Surfaces are unlit
and do not integrate scene lights or physically based shadowing. Procedural
arithmetic is not automatically cheaper than a texture lookup: surface paint
evaluates three projections with neighboring marks, so measure GPU cost at the
target resolution and overlap.
