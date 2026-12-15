# Rendering game UI with Mold

For a HUD or menu, I start with native Controls. They give me Mold's shapes
alongside ordinary labels and buttons, with the layout, clipping and input
that Godot already provides.

## Native Canvas rendering

Enable the editor plugin and use **Project → Tools → Create Mold UI**, or add
these nodes under a Control or CanvasLayer:

| Node | What it draws |
| --- | --- |
| `MoldPrimitiveControl` | Rectangles, discs, ellipses, regular polygons, their rims, and Line2D |
| `MoldPolylineControl` | Flat2D piecewise-linear paths |
| `MoldCurveControl` | Curves with the usual sampling, color and width controls |
| `MoldPolygonControl` | Simple convex or concave contours without holes |
| `MoldUiLayer` | A group of native Controls you manage through handles |

They draw native CanvasItem meshes. They don't need a `MoldWorld`, HUD camera,
OIT compositor or render texture. C# types live in `Mold.UI`; import
`Mold` and `Mold.UI`. GDScript exposes global classes with snake_case members.

### Authoring

`Shape`, `Style`, `Polyline`, `Curve` and `Polygon` use Mold's editable
Resources. Changes to their properties update the graphic. Defaults are local
to scene instances; explicitly shared Resources remain shared. Use
the native resource menu's **Make Unique** when you want to edit one graphic
independently, or **Make Unique + Local to Scene** in the compact locality
menu to also isolate future scene instances.
Style owns its Paint/Pencil fields; geometry owns immutable point records.
`MoldCurveControl` stores only its Curve root. See [Resource ownership](resource-ownership.md).

For paths, click **Edit Points / Done** beside the geometry resource. Drag points
or tangents; Shift-click selects several. Hold Ctrl/Cmd for the displayed snap
interval, shown while editing. **Geometry → Flatten Z to 0 (Copy)** explicitly
creates a flat copy when needed. Escape cancels a drag or leaves point editing. Completed edits and
Make Unique support Undo/Redo. The Inspector also exposes point colors,
thickness and curve handle modes.

## Coordinates and sizing

Geometry uses local UI units, with +X right and +Y down. Paths use the XY
coordinates of their Vector3 points; Z is ignored by canvas rendering.
Arc angle zero points along local +Y (down), and positive angles advance toward
+X (right), appearing counterclockwise with an unflipped Control. Widths and
dash lengths scale with the Control and its canvas.

Primitive sizing has two modes, set through `Sizing` / `sizing`:

- `Rect` centers the shape in the Control rectangle. Rectangles and ellipses use its width and height;
  discs and regular polygons fit the smaller dimension. Rims fit by their outer edge.
- `Authored` keeps the dimensions and coordinates you supplied, relative to the
  Control origin. `SetShape` / `set_shape` selects this mode.

Resizing the rectangle doesn't change authored thickness, roundness or dash
length. Lines keep their authored endpoints, with the rectangle-center offset
added in Rect mode.

## Retained drawing

When a script owns a group of indicators, `MoldUiLayer` saves you from managing
their child Controls directly. Create each element once and keep its handle:

```gdscript
var layer := MoldUiLayer.new()
add_child(layer)
var disc_rim := layer.create(MoldShape.disc_rim(40, 6), MoldStyle.transparent(Color.CYAN), 10)
disc_rim.set_position(Vector2(80, 80))
disc_rim.set_color(Color.ORANGE)
disc_rim.set_visible(false) # The handle remains valid.
disc_rim.release()
```

```csharp
using Godot;
using Mold;
using Mold.UI;

var layer = new MoldUiLayer();
AddChild(layer);
var disc_rim = layer.Create(MoldShape.DiscRim(40, 6), MoldStyle.Transparent(Colors.Cyan), 10);
disc_rim.SetPosition(new Vector2(80, 80));
disc_rim.SetColor(Colors.Orange);
disc_rim.Release();
```

GDScript names the path factories `create_polyline`, `create_curve` and
`create_polygon`; C# uses `Create` overloads. Handles can replace geometry
or style, change placement and visibility, and reveal a path. Geometry setters
keep the original Control type: use `SetShape` for primitives, `SetPolygon` for
polygons, and `SetCurve` for curves. `SetPolyline` also works on a curve Control
because it derives from `MoldPolylineControl`. `SetReveal` applies only to
polyline and curve Controls. C# throws for an incompatible setter; GDScript
ignores it. Release and create another element to switch geometry families.

Order values sort children stably: equal values keep their insertion order.
To put text between groups of shapes, use separate layer siblings.
Each element is one native Control; sharing a material doesn't guarantee one draw.

`Clear` / `clear` releases the elements and invalidates their handles.
A hidden element keeps its handle. Releasing twice is harmless. C# throws on
other stale-handle mutations; GDScript ignores them.

## Styles, appearances, and clipping

Standard, Paint and Pencil use Mold's coverage, color and appearance calculations.
UI gradients are evaluated in local Object space, including a shared Resource
whose saved setting is World. The UI Inspector shows Object (Canvas), while
leaving that Resource's world-rendering setting intact.

Canvas uses the explicit appearance Length setting. Geometry doesn't silently
change effect settings. Native `modulate` and `self_modulate` multiply the
resulting color and opacity. Opaque styles use normal UI alpha blending;
Dither uses a screen-space pattern to decide which pixels remain visible.

Use `clip_contents` for rectangular child clipping. Godot's silhouette
`clip_children` feature has its normal nesting and CanvasGroup limits.
Decorative Controls start with `MOUSE_FILTER_IGNORE`; change input properties
when making an interactive control. Runtime hit tests use the Control rectangle.

Billboards don't apply to a flat canvas. The inline UI Inspector hides that
setting and warns if an assigned Resource already enables it. Make the geometry
unique before changing a Resource also used by a world node.

## How UI data reaches the shader

There are two kinds of input: coordinates attached to the mesh, and properties
belonging to the Control. A path needs some extra numbers for its edges and
colors, so those travel in a small floating-point texture.

```mermaid
flowchart TD
    Edit[Shape, path or style update] --> CPU[Build or reuse a CanvasItem mesh]
    CPU --> Position[Position: local XY placement]
    CPU --> UV[UV: shape or path coordinates]
    CPU --> Path[Path texture: edge coordinates and point colors]
    Edit --> Params[Per-control parameters: colors, shape, dashes and custom values]
    Position --> Vertex[Vertex shader: placement and path-data lookup]
    UV --> Vertex
    Path --> Vertex
    Vertex --> Pixel[Fragment shader: coverage and color]
    Params --> Pixel
    Contour[Polygon contour texture] --> Pixel
    Pixel --> Effect[Paint or pencil]
    Effect --> Output[Native tint, clipping and canvas output]
```

Here is the layout when you need to inspect a mesh or write a custom material:

| Input | Contents | Why it is there |
| --- | --- | --- |
| Mesh position | Local XY, including edge support padding | Places the mesh and leaves room for a smooth edge |
| Mesh UV | Primitive coordinates, or progress/across coordinates along a path | Evaluates shapes, gradients and stroke effects |
| Path UV marker | A join marker encoded in UV.y | Chooses the right edge calculation for a stroke piece |
| Path texture, first pixel per vertex | Four analytic edge/cap coordinates | Measures the stroke edge and its end caps |
| Path texture, second pixel per vertex | Floating-point path color | Preserves HDR and Oklab interpolation values |
| Polygon contour texture | Contour points and colors | Evaluates polygon boundaries and color interpolation |
| Per-control parameters | Eleven groups of four numbers | Holds colors, geometry flags, shape settings and two custom-data values |

The vertex shader uses `VERTEX_ID` to read the two texture pixels belonging to
each path vertex. The texture uses nearest filtering so neighboring records
aren't blended together. Colors interpolate across the triangles afterward;
Oklab path colors are converted back to linear RGB before shading.

Forward+ and Mobile use instance shader parameters. Compatibility uses
per-control material parameters to stay within its hardware limits. The shader
calculations are the same. Native Canvas tint is applied with the appropriate
HDR 2D or ordinary 2D color conversion.

## Updates and resource lifetime

Color, gradient, custom-data and path-reveal changes update parameters without
rebuilding the mesh. Translation and rotation reuse geometry. A change in
screen-space scale may rebuild the small support fringe used for smooth edges.
Primitive arc and dash edits reuse a mesh when its support geometry stays valid.

Paths reuse the CPU tessellator, which turns their points into triangles.
Geometry changes also update their path texture. Polygon changes update their
contour texture. Shared shaders and cached material variants are reused;
leaving the tree releases the Control's material and mesh references.

C# geometry-store edits do not automatically mark UI Controls dirty. After
editing a path supplied through `SetPolyline`, call `SetPolyline` again or
`Refresh()` on that Control. `MoldCurveControl.SetCurve` bakes a sampled path;
call it again after editing the source curve to update the UI. Resource change
signals are handled separately and refresh authored geometry automatically.

An authored Style or geometry edit replaces that Control's corresponding
runtime override, including edits made while the Control is outside the tree.
Removing and re-adding a Control without authoring changes preserves its
overrides. Calling a runtime setter after a detached authoring edit installs a
new override that takes precedence when the Control rejoins the tree.

For animated UI, I keep the Controls and update their values. Use
`MeshBuildCount` / `mesh_build_count` to see whether an update rebuilt geometry,
and measure before changing thousands of paths every frame.

## Custom Canvas materials

Assign `CanvasMaterial` / `canvas_material`. A world material handle is a
different interface. The shader must declare `MOLD_UI_CONTRACT` and preserve
the canvas inputs.

This wrapper uses the standard canvas shader body:

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;
#define MOLD_UI_CONTRACT 1
#define MOLD_UI_BLEND_MODE 1
#include "res://addons/mold/ui/rendering/mold_canvas.gdshaderinc"
```

For C#, use `res://addons/mold/UI/rendering/` as the include directory.
Custom vertex or fragment code must preserve native tint, coverage, property
decoding and output color conversion. `mold_shader_data` and
`mold_shader_data_2` carry your per-control values.

After changing custom shader parameters from code, assign the material again
to refresh its cached copy.

An incompatible canvas material or World Custom style clears the Control's
rendering until repaired. Read `validation_message` (GDScript) or
`ValidationMessage` (C#) for the reason. Assigning a valid canvas material or
restoring a supported style rebuilds the mesh and material automatically.
Other Controls sharing a generated material keep their own leases.

## Samples

The **UI Showcase** draws four instruments through native Controls, with gameplay
behind a CanvasLayer. Expand `Interface/Speedometer` to find 16 graphics and
12 labels. Fixed-count dash arcs reveal whole ticks at a constant pitch.
Resizing doesn't recreate the gauge; the other instruments use retained UI layers.

The speedometer's authored geometry uses +Y up and a flipped parent scale.
That is a choice made by the sample, not a different canvas coordinate system.

## Current limits

- Planar primitives and Flat2D CPU paths only. Use world rendering for 3D,
  billboards, GPU-expanded paths, world LOD or OIT.
- Polygons are simple contours without holes.
- Rect and Authored sizing are available for primitives. Paths and polygons keep
  their authored coordinates.
- A layer keeps one Control per element. It doesn't combine every element into
  one mesh or provide immediate drawing.
- Runtime hit tests remain rectangular; editor point tools serve authoring.
- Canvas rendering has no world depth/stencil settings or compute requirement.

## Alternative: world-renderer HUD

Existing world-space Mold APIs remain available for 3D interface geometry or
projects that deliberately want camera-based rendering. The following setup is
an alternative and is not used by the native UI Showcase.

### Set up the camera and coordinates

For a simple HUD, start with this scene structure:

```text
HudRoot (Node3D, owns the Mold runtime)
├── Camera3D (orthogonal, current)
└── Interface (CanvasLayer)
    └── LabelsAndInput (Control)
```

Use one coordinate system for both shapes and controls. A `16 × 9` canvas is
convenient: `(0, 0)` is the top-left and `(16, 9)` is the bottom-right.
The following helper centers that canvas at the world origin and flips Y,
since UI coordinates run downward while Godot's world Y runs upward:

```csharp
private const float CanvasWidth = 16f;
private const float CanvasHeight = 9f;

private static Vector3 UiPoint(float x, float y) =>
    new(x - CanvasWidth * 0.5f, CanvasHeight * 0.5f - y, 0f);
```

```gdscript
const CANVAS_WIDTH := 16.0
const CANVAS_HEIGHT := 9.0

func ui_point(x: float, y: float) -> Vector3:
	return Vector3(x - CANVAS_WIDTH * 0.5, CANVAS_HEIGHT * 0.5 - y, 0.0)
```

Place the camera at `(0, 0, 10)`, looking along its default `-Z` direction.
Make it current, choose orthogonal projection, and set its size to `9`.
With the default Keep Height setting, this shows the whole canvas at 16:9.

Wider displays reveal more space at the sides. On narrower displays, either
letterbox the viewport or adjust the layout to fit the available area.

### Create the shapes once

Create an owned runtime when the HUD enters the tree and keep handles for its
visual elements. Manual LOD is a useful choice here because the HUD's screen
size is predictable.

These snippets belong in a `Node3D` script attached to `HudRoot`. Use the
coordinate helper above; C# also needs `using Godot;` and `using Mold;`.

```csharp
private MoldRuntimeInstance _ui = null!;
private MoldHandle _healthFill;

public override void _Ready()
{
    Camera3D camera = GetNode<Camera3D>("Camera3D");
    camera.Projection = Camera3D.ProjectionType.Orthogonal;
    camera.Size = CanvasHeight;
    camera.Position = new(0f, 0f, 10f);

    _ui = MoldRuntime.CreateInstance(this, new MoldWorldSettings
    {
        Capacity = 256,
        LodMode = MoldLodMode.Manual,
        RetainedUnusedMeshCount = 32,
    });

    _healthFill = _ui.Create(
        MoldShape.Rectangle(new Vector2(3.2f, 0.22f), 0.45f),
        MoldStyle.DualDirectional(
            new Color("55e6a5"), new Color("b4ff82"), Vector3.Right,
            MoldGradientSpace.Object, MoldStyle.BlendMode.Opaque,
            MoldColorInterpolation.Oklab),
        UiState(20));
    _healthFill.SetPosition(UiPoint(2.2f, 1.1f));
}

private static MoldRenderState UiState(int order) => new(
    SortingOrder: order,
    DepthTest: MoldDepthTest.Always,
    DepthWrite: MoldDepthWrite.Disabled,
    FaceCull: MoldFaceCull.Disabled);
```

```gdscript
var ui: MoldRuntimeInstance
var health_fill: MoldHandle

func _ready() -> void:
	var camera: Camera3D = $Camera3D
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CANVAS_HEIGHT
	camera.position = Vector3(0.0, 0.0, 10.0)

	var settings := MoldWorldSettings.new()
	settings.capacity = 256
	settings.lod_mode = MoldWorldSettings.LodMode.MANUAL
	settings.retained_unused_mesh_count = 32
	ui = MoldRuntime.create_instance(self, settings)

	health_fill = ui.create(
		MoldShape.rectangle(Vector2(3.2, 0.22), 0.45),
		MoldStyle.dual_directional(
			Color("55e6a5"), Color("b4ff82"), Vector3.RIGHT,
			MoldStyle.GradientSpace.OBJECT, MoldStyle.BlendMode.OPAQUE,
			MoldStyle.ColorInterpolation.OKLAB),
		ui_state(20)
	)
	health_fill.set_position(ui_point(2.2, 1.1))

func ui_state(order: int) -> MoldRenderState:
	return MoldRenderState.new(
		1, order, MoldRenderState.DepthTest.ALWAYS,
		MoldRenderState.DepthWrite.DISABLED,
		MoldRenderState.StencilFlags.DISABLED,
		MoldRenderState.StencilCompare.ALWAYS, 0,
		MoldRenderState.FaceCull.DISABLED)
```

`DepthTest.Always` lets the HUD draw regardless of scene depth. Disabling depth
writes prevents one UI shape from blocking later layers through the depth
buffer. Disabling face culling lets the shapes remain visible from either side.

Use a few consistent sorting orders, such as background `-100`, panels `0`,
values `10`, icons `20`, and alerts `100`. Different orders and blend modes can
split batches, so there is little reason to give every element a unique state.

These shapes are useful starting points:

| UI element | Mold geometry |
| --- | --- |
| Panel or filled bar | `Rectangle` |
| Border or focus outline | `RectangleRim` |
| Cooldown or objective progress | `DiscRim` with an angular span |
| Reticle, badge, or marker | `Disc`, `DiscRim`, or `RegularPolygon` |
| Divider or tick | `Line2D` |
| Minimap route or graph | `MoldPolyline` |
| Dashed radar or selection outline | `MoldDash` on a DiscRim or rim |

### Update the handles

During `_Process`, update the values that changed. For a bar, change its width
and move its center so the left edge stays in place:

```csharp
private void SetBar(MoldHandle handle, float left, float y, float fullWidth,
    float height, float value)
{
    float width = fullWidth * Mathf.Clamp(value, 0f, 1f);
    handle.SetShape(MoldShape.Rectangle(new Vector2(width, height), 0.45f));
    handle.SetPosition(UiPoint(left + width * 0.5f, y));
}
```

```gdscript
func set_bar(handle: MoldHandle, left: float, y: float,
		full_width: float, height: float, value: float) -> void:
	var width := full_width * clampf(value, 0.0, 1.0)
	handle.set_shape(MoldShape.rectangle(Vector2(width, height), 0.45))
	handle.set_position(ui_point(left + width * 0.5, y))
```

For a cooldown, keep the DiscRim's radius and change its angular span. For a route,
replace the path with `SetPolyline`/`set_polyline`. If many markers move at once,
use `UpdatePositions`/`update_positions_bulk`.

Keep the handles instead of releasing and recreating them every frame. Mold can
reuse their meshes and batches where possible. Store the values you need for
later edits, such as a DiscRim's radius, thickness, and dash settings, beside the
handle.

### Keep native text aligned

Create `Label`, `Button`, and other controls below a `CanvasLayer`. Use the HUD
camera to convert your logical coordinates into screen positions:

```csharp
Vector2 screen = camera.UnprojectPosition(UiPoint(x, y));
label.Position = screen;
```

```gdscript
var screen := camera.unproject_position(ui_point(x, y))
label.position = screen
```

Update these positions when the camera or viewport changes. Project two points
one logical unit apart to find the pixel scale for font sizes and control
bounds.

Native controls give you font shaping, localization, keyboard focus,
accessibility, clipping, and input handling. A button can use a `Control` for
its clickable area while Mold draws its background. Mold shapes do not inherit
Control anchors, containers, themes, clipping masks, or mouse filtering, so keep
that layout and interaction code in the native UI layer.

### Cleanup and world-space UI

Release the handles and dispose your owned runtime in `_ExitTree`. Disposing
the runtime also clears the shapes it owns. If you connect resize or other
signals, disconnect them when the HUD leaves the tree.

For a panel that belongs in the game world, use the same create-once and update
approach, but keep the normal depth test so scenery can hide it. Project its
text anchors through the gameplay camera if the text still uses screen controls.
