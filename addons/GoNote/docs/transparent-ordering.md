# Transparent ordering

If your scene uses overlapping transparency, choose its ordering mode early.
The choice affects both appearance and performance, especially when Mold shapes
mix with other transparent objects. A scene made entirely of opaque shapes can
keep the defaults: opaque shapes use normal batching in every mode.

## Choose an ordering mode

| Mode | A useful starting point when… | Trade-off |
| --- | --- | --- |
| `NativeCompatible` (default) | Mold shapes need to sort alongside ordinary engine objects. | The engine sorts individual objects, which adds submission work and can still fail at intersections. |
| `Batched` | You can arrange clear layers or have little transparent overlap. | Low ordering overhead, but batch slot order does not provide correct depth order for every shape. |
| `WeightedBlended` | You want stable overlapping transparency at a modest extra cost. | Requires OIT setup and approximates how overlapping colors mix. |
| `AdaptiveVoxel` | Your scene has many overlapping layers and benefits from a depth-aware approximation. | Requires OIT setup, three drawing passes, compute work, and extra storage. |

OIT means *order-independent transparency*: it combines participating pixels
without relying on object sorting. Both OIT algorithms are approximations, so
compare them using your actual colors, opacity, and camera movement.

Open the **Performance** example to compare the cost, and **Order Independent
Transparency** to inspect more complicated overlaps. NativeCompatible uses
RenderingServer instances, so it does not create a Node for every Mold shape.
Each sorted object owns a one-element MultiMesh carrying its property-texture
index in custom data. This avoids the shared instance-uniform buffer limit
(including Compatibility hardware capped at 4096 slots / 256 objects) while
retaining shared geometry and materials.

## Why overlaps are difficult

Ordinary transparency usually draws objects from back to front. That works when
one object is entirely behind another. When two transparent objects intersect,
part of each belongs in front, so a single object order cannot describe every
pixel. Camera movement can also change the chosen order and make the overlap
flicker.

NativeCompatible follows the engine's sorting rules. Use it for consistent
interaction with the rest of the scene, and try OIT if those rules make your
overlaps distracting.

## Choose a mode in code

In GDScript:

```gdscript
var settings := MoldWorldSettings.new()
settings.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.NATIVE_COMPATIBLE
var mold := MoldRuntime.create_instance(self, settings)
mold.transparent_ordering_mode = MoldWorldSettings.TransparentOrderingMode.WEIGHTED_BLENDED
```

In C#:

```csharp
var mold = MoldRuntime.CreateInstance(this, new MoldWorldSettings
{
    TransparentOrderingMode = MoldTransparentOrderingMode.NativeCompatible,
});
mold.TransparentOrderingMode = MoldTransparentOrderingMode.WeightedBlended;
```

## 3D priority and 2D canvas order

In 3D, `SortingOrder` (C#) / `sorting_order` (GDScript) is Godot's material
render priority. Its supported range is **-128 to 127**; authoring inspectors,
constructors, and later assignments clamp to that range. Higher priorities draw
later. Values that clamp to the same priority share the same batching identity.
Existing scenes keep their property names and normalize out-of-range values on
load. Priority does not disable depth testing, fix intersecting transparency, or
create a separate overlay. `RenderLayerMask` / `render_layer_mask` controls camera
visibility, not ordering. Nonzero priorities use the existing native fallback
when an OIT mode cannot preserve their ordering.

For 2D Mold Controls, use Godot's native `CanvasLayer.layer`, `z_index`,
`z_as_relative`, and sibling order. Mold draws through CanvasItem, so these also
order Mold against ordinary Controls and Node2Ds. A separate Mold sorting-layer
property would duplicate these controls and would not describe 3D ordering.

For example, create this scene using either language port:

```text
HUD (Node)
├── WorldOverlay (CanvasLayer, layer = 0)
│   ├── NativePanel (ColorRect, z_index = 0)
│   └── MoldPanel (MoldPrimitiveControl, z_index = 1)
└── TooltipLayer (CanvasLayer, layer = 10)
    └── Tooltip (Control)
```

The Mold panel appears above the native panel, while the tooltip canvas appears
above both regardless of their child Z indices. Relative Z indices add their
parent's Z index; turn off `z_as_relative` for an absolute Z index within the
canvas. Equal Z indices use scene-tree order. Keep input handling separate from
visual stacking: a higher Z index alone does not change Control input priority.

## Set up OIT

An OIT layer collects the participating transparent shapes, combines their
contributions, then blends the result into the camera image. Ordinary transparent
objects join that layer only when explicitly configured below.

```mermaid
flowchart LR
    A[Participating Mold shapes] --> C[OIT accumulation]
    B[Opted-in mesh objects] --> C
    D[Opaque scene depth] --> C
    C --> E[Combine color and visibility]
    E --> F[Blend OIT layer into camera image]
    G[Ordinary transparency] --> H[Draw before or after that layer]
    H --> F
```

OIT needs Forward+ or Mobile. Choosing an OIT mode on a world automatically
installs a controller for its viewport. Call `MoldRuntime.enable_oit(viewport)` /
`EnableOit(viewport)` to access that controller. Creating the controller alone
does not change a Batched world's ordering mode. Set `oit_enabled=false` to
send participating worlds through native rendering instead.

The controller follows the current camera and keeps existing compositor effects.

Use these queries to check what actually rendered:

- `status()` reports availability.
- `ordering_status()` explains the selected algorithm or a fallback.
- `effective_backend()` returns the backend used by the last render.
- `last_draw_count()` and `last_sample_count()` report the OIT work performed.

The first frames may use native rendering while GPU resources initialize.

Compatibility, headless rendering, XR, and inactive or disabled effects use
native ordering. Multiple viewports sharing a `World3D` also use native ordering
because they share instance visibility. Give independent OIT views separate
worlds so hiding a normal draw in one view cannot hide it in another.

Auto timing places the OIT layer before ordinary transparency in Forward+ and
afterward in Mobile. This matters for objects that have not opted into OIT.

## Choose when OIT draws

The viewport OIT controller exposes `render_timing`: `AUTO`, `BEFORE_TRANSPARENTS`, or `AFTER_TRANSPARENTS`. It applies to all OIT participants in that viewport and follows the active camera.

```gdscript
var oit := MoldRuntime.enable_oit(get_viewport())
oit.render_timing = MoldOitController.RenderTiming.AFTER_TRANSPARENTS
print(oit.effective_render_timing())
print(oit.timing_status())
```

```csharp
var oit = MoldRuntime.EnableOit(GetViewport());
oit.Set("render_timing", (int)MoldOitRenderTiming.AfterTransparents);
GD.Print(oit.Call("timing_status"));
```

Auto preserves the renderer default: before normal transparency in Forward+, afterward in Mobile. Mobile currently resolves an explicit BeforeTransparents request to AfterTransparents; `timing_status()` reports this fallback. Changes are applied by the controller before its next submitted frame.

Both choices run before built-in post-processing. The complete WeightedBlended or AdaptiveVoxel operation moves together. Before timing lets normal transparency blend over the OIT layer; after timing blends OIT over normal transparency. Opaque depth remains effective, and transparent materials that write depth can affect OIT visibility. Timing cannot interleave individual OIT fragments with nonparticipating transparent objects or guarantee inclusion in screen-color textures used for refraction. Opaque batching and NativeCompatible ordering are unchanged.

## Include ordinary meshes

An ordinary transparent object stays in the engine's transparent pass until it
opts into Mold OIT. It therefore appears above or below the complete OIT layer,
depending on render timing. To let it blend with participating Mold shapes:

1. Attach `addons/mold/oit/mold_oit_mesh_3d.gd` to a `MeshInstance3D`.
2. Create a `MoldOitMaterial` resource and assign it as the material override.
3. Set its `color` and optional `texture`, then choose an OIT ordering mode on the node.

`MoldOitMaterial` is a starting point for simple transparent objects. It is
unlit and double-sided, with a texture, vertex colors, and ordinary color/opacity
values. Native rendering and OIT use the same color and opacity.

Triangle surfaces in `ArrayMesh` and `PrimitiveMesh` are supported. Every surface
must use the supplied material, with zero render priority and no material overlay,
skinning, or blend shapes. If any surface is ineligible, the complete object
stays in native rendering. Keep editing the node's transform, mesh, material
color, and texture as usual; OIT follows those values.

The controller sends a fixed copy of the participating geometry and material
settings to the render thread. It hides each object's ordinary draw while OIT
owns it, then restores it when participation ends. Ordinary nodes in `NativeCompatible` or `Batched` remain normal native objects.
