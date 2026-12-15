# Custom materials

Custom materials let you draw Mold shapes with your own shader. Mold still
handles the meshes, transforms, batching, and visibility. You decide how the
shapes look.

This feature expects you to be comfortable writing Godot spatial shaders.
Use the shared spatial stages below to retain Mold's geometry, coverage and
output behavior while implementing your effect. Fully standalone shaders can
instead use the low-level instance-data helpers and own the entire shader.

## Getting started

1. Start a spatial shader with the shared stages below, then add your effect.
2. Create a `ShaderMaterial` using that shader.
3. Register it with the context that will draw your shapes.
4. Keep the returned material handle and use it in
   `MoldStyle.Custom`/`MoldStyle.custom`.
5. Draw shapes with that style, using retained handles or the immediate API.

A material registration belongs to one Mold world. Reuse its handle within that
world; register the material again if you need it in a different runtime.

## Custom shading with shared coverage

A fragment is the shader's work for one candidate pixel. Coverage describes how
much of that pixel the shape occupies, including its smooth edge. Mold keeps
shape coverage and thin-line opacity separate so each can use the right edge rule.

```mermaid
flowchart LR
    A[Shape data and points] --> B[Shared vertex processing]
    B --> C[Shape coverage and base color]
    C --> D[Enabled paint or pencil appearance]
    D --> E[mold_custom_fragment]
    E --> F[Shared output and color conversion]
    F --> G[Godot material render modes]
```

For effects that change color or cut out parts of a shape, use the shared
spatial path. Mold supplies vertex deformation, billboard projection, AA
padding, shape/dash/LOD coverage, point colors and final output. Your callback
only implements the effect.

This example draws a solid surface and lets the effect remove pixels. It uses a
hard edge cutoff when smooth MSAA coverage is unavailable. Save it as a
`.gdshader` and create a ShaderMaterial from it. Change
`runtime/rendering` to `Runtime/Rendering` for the C# addon:

```glsl
shader_type spatial;
render_mode unshaded, cull_back;
#define MOLD_INSTANCED
#define MOLD_BLEND_MODE 0
#define MOLD_COVERAGE_OUTPUT false
#define MOLD_CUSTOM_FRAGMENT
#define MOLD_CUSTOM_DATA
#include "res://addons/mold/runtime/rendering/mold_spatial_common.gdshaderinc"

void mold_custom_fragment(vec2 uv, vec4 fragment_coord, inout vec4 color, inout vec2 coverage) {
    // x boosts brightness; w switches the cutout on. Zero keeps the base color.
    vec4 effect = mold_custom_data();
    color.rgb *= max(1.0 + effect.x, 0.0);
    if (effect.a > 0.5) discard;
}

#include "res://addons/mold/runtime/rendering/mold_spatial_processors.gdshaderinc"
```

Define the callback after the common include and before the processors include.
The callback receives `UV` and `FRAGCOORD` explicitly as `uv` and
`fragment_coord`; Godot processor built-ins are not directly available inside
ordinary custom functions. The package owns `vertex()` and `fragment()`: Godot requires varying assignments
inside processor functions. Leave `MOLD_CUSTOM_FRAGMENT` undefined for the stock effect. You can also include
`mold_instance_data.gdshaderinc` for low-level data helpers; it is safe to combine
with the common include.

### How color and coverage move through the shader

The fragment runs these operations in order:

1. `mold_evaluate_coverage(uv, fragment_position)` returns a `vec2`: analytic
   shape coverage in `x`, thin-line opacity in `y`. It may discard for LOD.
2. `mold_evaluate_base_color(uv)` returns straight linear RGBA, including the
   backend's point colors and supported style color evaluation.
3. `mold_apply_appearance(uv, color, analytic_coverage)` applies enabled
   paint/pencil code using that backend's existing bindings.
4. `mold_custom_fragment(uv, fragment_coord, color, coverage)` modifies linear color/coverage or
   discards. It must preserve separate analytic and thin-line coverage values.
5. `mold_prepare_output(color, coverage, fragment_position)` applies Mold's
   opaque/transparent/dither coverage rules and may discard. It returns color
   before renderer transfer; it does not assign Godot outputs.
6. The processor converts RGB once using `mold_output_color`, assigns `ALBEDO`,
   and assigns `ALPHA` only when `MOLD_WRITE_ALPHA` is defined.

Opaque fallback clips ordinary analytic edges at `0.5`, but dithers subpixel
thin lines. Multiplying the two coverage components together prematurely loses
that distinction. Paint/pencil ordering and their coverage effects remain part
of the stock path. A registered custom material does not automatically receive
an appearance snapshot or unlock custom gradient styles.

With `MOLD_CUSTOM_DATA`, `mold_custom_data()` and `mold_custom_data_2()` read the
existing raw RGBA streams in the fragment. They share the resolved instance
index, including the stock native index override. GPU-polyline stream materials
use index zero and their existing property uniforms, not the MultiMesh instance
texture. No extra `vec4` varyings or changes to the seven-texel layout are needed.

### Choose the output and render modes

The shared stages do not rewrite the material's `render_mode`. Pair the
compile-time output policy with the shader header:

| Policy | Defines | Header requirements |
| --- | --- | --- |
| Opaque hard fallback | `MOLD_BLEND_MODE 0`, `MOLD_COVERAGE_OUTPUT false`; omit `MOLD_WRITE_ALPHA` | Opaque depth behavior; no alpha output. |
| Opaque MSAA coverage | `MOLD_BLEND_MODE 0`, `MOLD_COVERAGE_OUTPUT true`, `MOLD_WRITE_ALPHA` | `blend_mix, alpha_to_coverage_and_one`, with depth writes such as `depth_draw_always`; use with MSAA. |
| Transparent | `MOLD_BLEND_MODE 1`, `MOLD_COVERAGE_OUTPUT false`, `MOLD_WRITE_ALPHA` | `blend_mix`; choose depth policy explicitly. |
| Dithered cutout | `MOLD_BLEND_MODE 4`, `MOLD_COVERAGE_OUTPUT false`; omit `MOLD_WRITE_ALPHA` | Opaque depth behavior. |

Writing `ALPHA = 1.0` unconditionally changes Godot's rendering classification.
Keep output and state decisions consistent. The stock shader factory still
selects these variants for built-in materials; registration does not invoke
that factory to change an arbitrary custom shader.

## Optional surface coordinates

Define only the fields your effect needs before including the common file:

| Define | Fragment value | Meaning |
| --- | --- | --- |
| `MOLD_SURFACE_POSITION_OS` | `mold_position_os` | Generated surface in the original instance's object frame. |
| `MOLD_SURFACE_POSITION_WS` | `mold_position_ws` | Generated surface in absolute world coordinates. |
| `MOLD_SURFACE_NORMAL_OS` | `mold_normal_os` | Surface normal in the original instance frame. |
| `MOLD_SURFACE_NORMAL_WS` | `mold_normal_ws` | Surface normal in world coordinates. |

Positions include shape deformation, AA geometry expansion and billboarding.
Object coordinates remain in the original instance frame even when a ribbon
was generated in view space. Ordinary normals retain authored orientation under
nonuniform/mirrored transforms; billboard normals follow the generated basis.
Billboard ribbon normals follow the actual AA-padded triangle, with two peer
vertices regenerated through the same geometry and padding helpers.
`Flat2D`/`FLAT_2D` strokes retain their authored local `+Z` shading normal.
For GPU streams this remains true when point Z varies. These are authored shading normals, rather
than a promise of triangle-perpendicular normals for nonplanar flat strokes.

Call `mold_normalize_normal(normal)` after interpolation. Degenerate normals
return finite zero; singular inverse object frames return zero coordinates.
Normals are not automatically flipped for back faces. Existing paint/pencil
coordinates retain their established artistic meaning.

Treat these values as read-only. Request only the fields your effect uses:
passing surface data from vertex to fragment consumes shader resources,
particularly on Mobile. Accurate normals for thin 3D lines and billboard ribbons
also require extra vertex calculations; an effect that only requests position
does not pay that normal-calculation cost.

### Supported drawing paths

Use the shared stages with these drawing-path limits in mind:

- Ordinary custom shapes retain single-color styles and material-owned states.
- Custom materials do not automatically inherit paint/pencil parameter binding.
- The polygon renderer does not accept Custom materials.
- GPU-polyline shaders need their own backend wrapper and
  `MoldGpuPolyline=true` metadata; see the stream section below.
- Arbitrary Custom materials use normal engine rendering when Mold OIT is
  active. Shared stages do not add custom-effect OIT support.
- Canvas/UI shaders have a separate interface.

## Register and draw

**C#**

```csharp
using Godot;
using Mold;

public partial class CustomMoldExample : Node3D
{
    private MoldRuntimeInstance _mold = null!;
    private MoldHandle _shape;

    public override void _Ready()
    {
        _mold = MoldRuntime.CreateInstance(this);

        Shader shader = GD.Load<Shader>(
            "res://materials/mold_hologram.gdshader");
        ShaderMaterial material = new() { Shader = shader };

        MoldMaterialHandle materialHandle = _mold.RegisterMaterial(material);
        MoldStyle style = MoldStyle.Custom(materialHandle, Colors.Cyan);

        _shape = _mold.Create(
            MoldShape.Cuboid(new Vector3(2, 2, 2), 0.25f),
            style);
    }

    public override void _ExitTree()
    {
        if (_shape.IsValid)
            _shape.Release();
        _mold.Dispose();
    }
}
```

**GDScript**

```gdscript
extends Node3D

var mold: MoldRuntimeInstance
var shape: MoldHandle


func _ready() -> void:
	mold = MoldRuntime.create_instance(self)

	var shader := load("res://materials/mold_hologram.gdshader") as Shader
	var material := ShaderMaterial.new()
	material.shader = shader

	var material_handle := mold.register_material(material)
	var style := MoldStyle.custom(material_handle, Color.CYAN)
	shape = mold.create(
		MoldShape.cuboid(Vector3(2.0, 2.0, 2.0), 0.25),
		style,
	)


func _exit_tree() -> void:
	if shape and shape.is_valid:
		shape.release()
	if mold:
		mold.dispose()
```

The handle works while its world, registered material, and shader remain valid.
Check `IsValid`/`is_valid` if you keep it in a system that might outlive the
runtime. A handle registered with one world cannot be used in another.

## Use a custom material in the editor

1. Create a `.gdshader` using the include path for your language version.
2. Create a `ShaderMaterial` with that shader and set its shader parameters.
3. Add or select a `MoldPrimitive3D` or `MoldPolyline3D`.
4. Expand its `MoldStyleResource` and set **Mode** to **Custom**.
5. Assign **Custom Material** and choose the shape's **Color**.

The node handles registration when it joins a runtime and unregisters when it
leaves. It also supplies the instance data for the editor preview. Custom styles
currently expose one color, so the dual-color controls are hidden.

## Reading instance data

Each shape uses seven floating-point RGBA texture entries, also called texels.
Read them with `mold_instance_fetch(resolved_instance_index, slot)`. In `vertex()`,
resolve the index before reading any instance or custom-data texture:

```glsl
int resolved_instance_index = INSTANCE_CUSTOM.z > 0.5
    ? int(INSTANCE_CUSTOM.x) + int(INSTANCE_CUSTOM.y) * 1024 : INSTANCE_ID;
```

Ordinary batches use `INSTANCE_ID`. NativeCompatible draws encode the original
record index in `INSTANCE_CUSTOM`, split into two chunks for Compatibility
precision. Ignoring that override can make native draws read another shape’s
properties. The shared spatial processors already resolve it. Use the constants
from the include file for texture slots.

| Slot | Constant | Contents |
| ---: | --- | --- |
| 0 | `MOLD_INSTANCE_PRIMARY_COLOR` | Primary color, with linear RGB and alpha. |
| 1 | `MOLD_INSTANCE_SECONDARY_COLOR` | Secondary color slot; custom styles currently use a single color. |
| 2 | `MOLD_INSTANCE_SHAPE_DATA` | Dimensions and parameters that depend on the shape. |
| 3 | `MOLD_INSTANCE_DASH_DATA` | Dash spacing, profile, and related settings. |
| 4 | `MOLD_INSTANCE_FLAGS` | Emission strength, 2D flag, deformation kind, and packed flags. |
| 5 | `MOLD_INSTANCE_GRADIENT_DATA` | Gradient direction, extent, and mode data. |
| 6 | `MOLD_INSTANCE_LOD_DATA` | LOD coverage, inverted-dither flag, and planar angular range. |

The helpers cover the most common operations:

- `mold_instance_fetch(instance_id, slot)` reads one texture entry.
- `mold_local_aa_quality(flags_data)` returns Off (`0`), Medium (`1`), or High (`2`).
- `mold_lod_visible(lod_data, FRAGCOORD.xy)` tells you whether to keep a pixel
  during a continuous LOD fade.
- `mold_output_color(linear_color)` prepares Mold's RGB for the renderer.

Mold reserves the uniform name `mold_instance_data` and fills it for each batch.
Leave that parameter to Mold.

## Per-shape shader data

Custom styles can carry two independent raw `Vector4` values that do not affect
batching. Both default to zero. Supply the first to `MoldStyle.Custom`/`MoldStyle.custom`, change it with
`WithShaderData`/`with_shader_data`, or update a retained handle with
`SetShaderData`/`set_shader_data`. Bulk updates are available through the context.

```csharp
var style = MoldStyle.Custom(materialHandle, Colors.Cyan,
    new Vector4(seed, phase, intensity, variant));
shape.SetShaderData(new Vector4(seed, phase + delta, intensity, variant));
```

```gdscript
var style := MoldStyle.custom(material_handle, Color.CYAN,
    Vector4(seed, phase, intensity, variant))
shape.set_shader_data(Vector4(seed, phase + delta, intensity, variant))
```

Read the value with `mold_custom_data_fetch(resolved_instance_index)`. It is stored in a
separate RGBA floating-point texture, so its components are not color-converted.
Mold reserves `mold_custom_instance_data` and binds it for custom batches and
editor previews.

Built-in materials do not allocate or upload either custom-data channel. Custom
materials upload both channels without inspecting which helpers the shader uses.

The second vector is `ShaderData2` / `shader_data_2`. Pass it after the first
vector in `Custom` / `custom`, copy a style with `WithShaderData2` /
`with_shader_data_2`, or update a handle with `SetShaderData2` /
`set_shader_data_2`. Context bulk updates use `UpdateShaderData2` (C#) or
`update_shader_data_2_bulk` (GDScript). Updating either vector preserves the other.

```csharp
var style = MoldStyle.Custom(materialHandle, Colors.Cyan,
    new Vector4(progress, frequency, seed, edgeWidth),
    new Vector4(highlight.R, highlight.G, highlight.B, brightness));
shape.SetShaderData2(new Vector4(highlight.R, highlight.G, highlight.B, brightness));
```

```gdscript
var style := MoldStyle.custom(material_handle, Color.CYAN,
    Vector4(progress, frequency, seed, edge_width),
    Vector4(highlight.r, highlight.g, highlight.b, brightness))
shape.set_shader_data_2(Vector4(highlight.r, highlight.g, highlight.b, brightness))
```

Read it with `mold_custom_data_2_fetch(resolved_instance_index)`. Mold binds the reserved
`mold_custom_instance_data_2` sampler independently of the first texture, keeping
existing shader addressing unchanged. Both vectors are supported by retained
and immediate drawing, editor previews, and custom GPU-polyline materials.
The inspector exposes both fields in Custom mode. These are raw floats: color
conversion, if needed, belongs to the application and shader.

**Packed values for shape shaders**

You only need these details when implementing the corresponding shape features:

- `flags.w` uses bit `1` to enable local anti-aliasing and bit `32` to choose
  High quality. Enabled without bit `32` means Medium. Without bit `1`, AA is Off.
- Billboard flags use bit `2` for a billboard and bit `16` for the world-Y mode.
- For rounded rectangles and rectangle rims, negative `shape_data.y` means
  corner-local rounding and stores `-width / height`. Non-negative values use
  the shape-relative encoding. Handle both if your shader supports both.
- For rectangles, rectangle rims, regular polygons, and their rims,
  `lod_data.zw` holds the angular start and span in radians. The full shape uses
  `vec2(0.0, TAU)`. `lod_data.xy` still holds the LOD fade values.

## Example: Perlin dissolve

Use the **Custom Dissolve** example as a reference for implementing a material
that consumes Mold's per-shape shader data:

- [GDScript scene](../examples/custom_dissolve/custom_dissolve.tscn),
  [controller](../examples/custom_dissolve/custom_dissolve.gd), and
  [shader](../addons/mold/runtime/rendering/custom_dissolve.gdshader).
- [C# scene](https://github.com/dklassic/MoldGodot/blob/v1.0.0/ports/csharp/examples/custom_dissolve/custom_dissolve.tscn),
  [controller](https://github.com/dklassic/MoldGodot/blob/v1.0.0/ports/csharp/examples/custom_dissolve/CustomDissolve.cs), and
  [shader](https://github.com/dklassic/MoldGodot/blob/v1.0.0/ports/csharp/addons/mold/Runtime/Rendering/custom_dissolve.gdshader).

Open `examples/custom_dissolve/custom_dissolve.tscn` in your project and run the
current scene (F6). The adjacent `custom_dissolve.tres` is a reusable
`ShaderMaterial` asset. Its shader lives in the Mold addon’s runtime rendering
folder and uses relative includes; the example only supplies the material,
controller, and scene.

The scene draws five spheres and five rounded cuboids with one registered custom
material. Each shape carries `Vector4(progress, frequency, seed, edge_width)` in its first data vector:

| Component | Meaning |
| --- | --- |
| x | Dissolve progress: 0 is fully intact, 1 is fully invisible. |
| y | 3D noise frequency in deformed object coordinates. |
| z | Per-shape offset selecting a different noise pattern. |
| w | Width of the colored band at the cutout edge; 0 disables it. |

Disable **Animate staggered dissolve** to scrub all shapes with the manual
progress slider. Frequency and edge width remain editable while animating.
The second vector supplies per-shape highlight color and brightness:
`Vector4(linear_red, linear_green, linear_blue, brightness)`. The controller
converts its highlight palette from sRGB to linear RGB before packing it; the
shader converts the result for the renderer. Different columns demonstrate
different highlight colors. Updating progress in the first vector preserves
the second vector. Both dissolve amounts and highlight colors retain the same
material identity.
Different mesh families still form separate batches.

The shader evaluates texture-free **3D gradient Perlin noise**, clips fragments
below the threshold, and colors a narrow surviving band. It handles progress
endpoints explicitly and preserves continuous-LOD dithering. Noise is sampled
after rounded-primitive deformation, so it follows the shape without UV seams;
object scaling stretches the pattern.

The example scene uses spheres and rounded cuboids. Its shader uses the
shared stages, including planar masks, billboards, capsule/torus deformation and
CPU polyline coverage. It requests object-space surface position/normal and
both custom-data streams; noise and simple directional shading are its only
custom calculations. It uses opaque cutout output with hard coverage fallback,
not the separate MSAA alpha-to-coverage wrapper.

Shading and edge-color blending happen in linear RGB, and Mold converts the
finished color once for the active renderer. Supply the highlight vector in
linear RGB as the example controller does.
The material does not automatically inherit paint/pencil appearances. Cutout
holes do not generate interior surfaces, change collision, or release fully
dissolved handles. It does not use alpha blending. A bright edge does not
require bloom.

With the shared stages, read `mold_custom_data()` and `mold_custom_data_2()`
inside the effect callback. Mold resolves which shape owns those values. Keep
`CUSTOM0` available for rounded-template deformation; it is mesh data, not the
per-shape shader-data channel.
See the example controller's `set_shader_data` / `SetShaderData` calls for the
complete registration and update flow. Frequent updates currently upload batch
property textures, so profile that cost before scaling this animation to large
populations.

## Rounded 3D primitives

Rounded cuboids, cylinders (including lines), regular prisms, and pyramids use template
meshes. The vertex shader turns that template into the requested shape. The
shared processors do this for you. In a standalone shader, call
`mold_deform_rounded` once in `vertex()`, before other deformation or transforms.

The helper include is `runtime/rendering/mold_rounded_primitive.gdshaderinc` in
GDScript and `Runtime/Rendering/mold_rounded_primitive.gdshaderinc` in C#.
It takes shape data, `CUSTOM0`, and the `VERTEX`/`NORMAL` inout values. Deformation
kind `3` identifies rounded cuboids, cylinders, and prisms; kind `4` identifies
rounded pyramids. The same helper handles both. Kinds `1` and `2` remain capsules
and tori and require their existing handling. Use the flags discriminator, not a shape-data
value alone, because 2D masks reuse shape-data codes.

For kind `3`, `shape_data.yzw` is the normalized fillet radius on each axis and
`CUSTOM0.xyz` stores the reference direction as full-precision floats. Reserve
that attribute when extending these templates. For kind `4`, `shape_data.yzw`
contains roundness, height/diameter, and `cos(pi/sides)`; `shape_data.x` selects
the pyramid branch inside the helper. At full roundness the pyramid reaches
its insphere. The helper updates positions
and normals; templates do not supply tangent frames. Custom tangent-space
normal mapping must construct its tangent frame for the deformed surface.

UVs stay fixed on the template, which keeps textures attached while the shape
animates. If a texture needs a fixed physical density, derive its coordinates
from the deformed position instead. The public `SetScale` operation still stretches geometry.

CPU mesh consumers also receive template geometry. For collision, export, or
CPU picking that needs surface triangles, evaluate the deformation explicitly;
Mold's visibility and selection bounds continue to use the logical shape bounds.

## Keeping shapes in the same batch

Register a material once per world and reuse the handle for shapes that should
render together. Registering the same material twice creates separate material
identities, so those shapes cannot share a material batch.

Matching handles alone are not enough: the mesh, detail, render state, visual
layer, sorting order, and local anti-aliasing also need to match. See
[batching](batching.md) if the batch count is higher than you expect.

Mold duplicates your `ShaderMaterial` when a batch is created. Each copy gets its
own instance-data texture, which prevents batches from overwriting each other's
data.

Set shader parameters before registering the material, then treat that source
material as fixed. Changing it later does not update copies that already exist.
For a new set of parameter values, register a new material, create a new custom
style, and apply it with `SetStyle`/`set_style`. The shape moves to the new
material batch and can keep its mesh.

For values that change frequently, use the supported per-shape data, such as
color, or global shader data that your own system manages.

## Render-state settings

Your custom shader owns its blend mode, depth test and writes, face culling,
lighting, and stencil declarations. Set these in the shader itself.

Mold still applies the visual layer mask to the `MultiMeshInstance3D`, and maps
`SortingOrder`/`sorting_order` to material render priority in the `-128` to `127`
range. The other render-state fields can split batches, but do not override
your shader. If a depth or culling option seems to do nothing, check the shader's
`render_mode`.

## Standalone shaders

Mold includes a helper file for reading the data belonging to each shape.
Choose the include path for your language version:

- C#: `res://addons/mold/Runtime/Rendering/mold_instance_data.gdshaderinc`
- GDScript: `res://addons/mold/runtime/rendering/mold_instance_data.gdshaderinc`

This example colors a mesh and supports continuous LOD transitions. It is a
useful starting point for cuboids, spheres, and rounded primitives. Save it as
`res://materials/mold_hologram.gdshader` to use the registration examples above,
and change the include path if you are using C#.

```glsl
shader_type spatial;
render_mode unshaded, cull_back;

// Use the path for your installed language version.
#include "res://addons/mold/runtime/rendering/mold_instance_data.gdshaderinc"
#include "res://addons/mold/runtime/rendering/mold_rounded_primitive.gdshaderinc"

varying flat vec4 mold_color;
varying flat vec4 mold_lod;

void vertex() {
	int resolved_instance_index = INSTANCE_CUSTOM.z > 0.5
		? int(INSTANCE_CUSTOM.x) + int(INSTANCE_CUSTOM.y) * 1024 : INSTANCE_ID;
	vec4 flags = mold_instance_fetch(resolved_instance_index, MOLD_INSTANCE_FLAGS);
	if (flags.z > 2.5 && flags.z < 4.5) {
		vec4 shape = mold_instance_fetch(resolved_instance_index, MOLD_INSTANCE_SHAPE_DATA);
		mold_deform_rounded(shape, CUSTOM0, VERTEX, NORMAL);
	}
	mold_color = mold_instance_fetch(
		resolved_instance_index, MOLD_INSTANCE_PRIMARY_COLOR);
	mold_lod = mold_instance_fetch(
		resolved_instance_index, MOLD_INSTANCE_LOD_DATA);
}

void fragment() {
	// Required when the world uses Continuous LOD. Without this, both meshes
	// in a transition can be visible at once.
	if (!mold_lod_visible(mold_lod, FRAGCOORD.xy)) {
		discard;
	}

	ALBEDO = mold_output_color(mold_color.rgb);
}
```

`mold_output_color` converts Mold's linear RGB to the output the current Godot
renderer expects. Use it for colors you read from Mold. Values that are already
in the output color space do not need that conversion again.

For transparency, choose a transparent `render_mode` and write `ALPHA`.
For lighting, remove `unshaded` and use the normal spatial shader outputs.
Mold does not change your shader's render modes for you.

## Supporting more shapes

The shared spatial stages already provide the stock geometry and coverage
calculations. The following work is needed only when owning a standalone
processor instead of using that shared path.

The minimal shader colors the submitted mesh. To match the built-in appearance,
add the parts needed by your chosen shapes:

- **2D shapes:** implement their signed-distance masks. They all use a quad,
  so without the mask even a disc looks rectangular.
- **Capsules and tori:** apply their vertex deformation data to get the requested
  dimensions and, for tori, angular span and end caps.
- **Billboards and camera-facing lines:** turn or project the vertices toward
  the camera.
- **Dashes and thin lines:** add the fragment masks and edge coverage.
- **Polylines:** handle their vertex expansion and stroke coverage. Combine
  point color with the primary instance color for per-point tinting. CPU meshes
  provide float RGBA in `CUSTOM3`; reading `COLOR` instead loses HDR values and
  alpha precision. See [point-color precision](gpu-polylines.md#point-color-precision)
  for the CPU attribute layout.
- **Continuous LOD:** call `mold_lod_visible` as shown above. Otherwise both
  meshes can appear at once during a transition. Manual or Discreet
  LOD avoids that two-mesh fade.

The built-in header factories are `mold_shader.gd` in GDScript and
`MoldShaderLibrary.cs` in C#. They include `mold_spatial.gdshaderinc`, which
combines the common declarations/stages and package-owned processors. Prefer
that shared extension path when your effect can retain Mold's geometry rules.

## GPU-polyline materials

Custom materials must opt in with boolean metadata `MoldGpuPolyline = true` and
implement the GPU shader contract. C# can start with
`MoldGpuPolylineRenderer.CreateShader(mode, state)`; GDScript can assign
`MoldGpuPolylineRenderer.shader_source(mode, state)` to a Shader's `code`.
Set the metadata on the ShaderMaterial, then use `SetMaterial`/`set_material` on a
stream, or register it as the retained path's custom material. Mold duplicates the
material before setting uniforms. The custom shader owns its render modes;
changing the stream's render state does not rewrite custom shader source.
For the shared effect hook, define `MOLD_GPU_POLYLINE` and omit
`MOLD_INSTANCED` before including the common file; define the same callback
and include the processors afterward. The stream supplies ordinary property
uniforms, point/segment textures and one-record custom-data textures. The
`MOLD_CUSTOM_DATA` accessors use index zero automatically. Select a render header
consistent with the intended output policy, just as for mesh-instance effects.

The lower-level `mold_gpu_polyline.gdshaderinc` exposes the point/segment texture
layout and vertex attribute generator for standalone customization.

See [GPU polylines](gpu-polylines.md) for stream setup and backend selection.

## Immediate drawing

Custom styles also work with an immediate frame. Register the material on the
same context that creates the frame, then reuse its style for the commands you
want to draw together. The same mesh and render-state batching rules apply.

## Troubleshooting

### Registration is rejected

Use a valid `ShaderMaterial` with an assigned `Shader`. When drawing, make sure
the material handle belongs to the same world as the shape.

### A material handle fails in another runtime

Material handles belong to one world. Register the material with each runtime
and use the handle belonging to the world that owns the shape.

### The shape ignores its color

With the shared stages, preserve or deliberately modify the callback's linear
`color`; the processor handles the final transfer. In standalone shaders, read
`MOLD_INSTANCE_PRIMARY_COLOR` and pass its RGB through `mold_output_color` once.
Missing data or applying the conversion twice can produce incorrect colors.

### Every 2D shape looks rectangular

The low-level standalone example supplies no planar mask, so even a disc or
DiscRim uses the complete quad. Use the shared stages to retain Mold's masks.

### Instances use the wrong transforms

Let Godot apply the MultiMesh instance transform. Read per-shape values with
`INSTANCE_ID` through the supplied include, and do not apply the instance transform
a second time in custom vertex code.

### Shapes overlap during an LOD transition

The shared coverage stage applies LOD visibility automatically. In standalone
shaders, apply `mold_lod_visible` in the fragment, or choose Manual or discrete
Automatic LOD for that world.

### A render-state setting has no effect

Custom spatial shaders own their render modes. Mold does not rewrite depth,
culling, blend, or stencil declarations; see [render-state settings](#render-state-settings).

### The batch count is higher than expected

Reuse one material registration and compare mesh/detail, render state, layer,
sorting order, and local anti-aliasing. See [batching](batching.md).
