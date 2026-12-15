# Architecture

I usually think of Mold in three parts: what I want to draw, the shapes I want
to keep, and the renderer that puts them on screen. Most game code only needs
the first two. This guide shows where the rest fits when you want to look deeper.

## The big picture

```mermaid
flowchart TD
    Code[Your game code] --> API[MoldContext: create and update shapes]
    Authoring[Scene nodes and Resources] --> API
    API --> World[Internal world: owns shapes and their handles]
    World --> Meshes[Mesh cache: reuse geometry]
    World --> Batches[Batches: group compatible shapes]
    Meshes --> Batches
    Batches --> GPU[Upload changed data and submit draws]
    GPU --> Shader[Shape coverage, color and appearance]
    Shader --> Viewport[Viewport image]
    UI[UI Controls] --> Canvas[CanvasItem meshes and UI shader]
    Canvas --> Viewport
```

The internal world is implemented by the internal `MoldWorld` class in C# and
by `runtime/core/mold_world.gd` in GDScript. The GDScript script extends `Node3D`
without declaring `class_name MoldWorld`; `MoldRuntime` preloads and instantiates
it internally. Use `MoldRuntime`, `MoldRuntimeInstance`, and `MoldContext` to access
the runtime.

World shapes and UI Controls have different owners. Use the world API for
procedural scene content, and native Controls when you want layout, clipping
and input. They reuse the shape calculations where those apply.

## Choosing who owns the runtime

For most procedural systems, create a `MoldRuntimeInstance` with
`MoldRuntime.CreateInstance(node)` in C# or
`MoldRuntime.create_instance(node)` in GDScript. Keep it for as long as the
system needs to draw, then dispose it. This gives you control over its settings,
mesh cache, and cleanup.

There are also two shortcuts:

- `MoldRuntime.For(node)`/`MoldRuntime.for_node(node)` shares a runtime within
  the current scene or `SubViewport`. This is what the authoring nodes use.
- `MoldRuntime.Create(...)`/`MoldRuntime.create(...)` uses the shared runtime
  for the root viewport. It is convenient for a small script, but it survives
  scene changes, so remember to release the shapes you create.

Mold hides its renderer nodes in the scene tree. Owned and automatic runtimes
also shut down when their scene or `SubViewport` goes away. Disposing your owned
runtime yourself is still the clearest way to say that your system is done. For a
child node, the `owner` argument selects its enclosing lifecycle container.
Freeing that child does not shut down the runtime while its scene or
`SubViewport` remains; dispose it in the child’s cleanup callback.

## Creating and updating shapes

Creating a shape returns a `MoldHandle`. Keep that handle and use it to move,
recolor, resize, or release the shape. Mold stores its own copy of the shape and
style, so changing the original descriptor later does not change an existing
shape.

Handles also remember which world and slot they belong to. When a slot is
reused, it gets a new generation number. This prevents an old handle from
accidentally editing a newer shape, and keeping a shape handle does not keep its
world alive.

Mold tracks transform changes separately from color and other property changes.
Moving a shape therefore does not require repacking its unchanged colors,
dashes, or emission. Releasing a shape fills its batch slot with the last entry,
so batches stay compact without shifting every remaining shape.

Rectangle and cylinder lines store their endpoints in local space. Mold combines
the line's placement with the handle's transform. Moving endpoints reuses the
same mesh. Rounded cylinder lines also update per-instance fillet radii so their
ends stay round as their lengths change.

## How data reaches the screen

The mesh says where a shape's vertices begin. Its instance data says where to
place it and how it should look. An *instance* is simply one use of a mesh.

```mermaid
flowchart LR
    Handle[Handle update] --> Dirty{What changed?}
    Dirty -->|Position, rotation or scale| Transform[MultiMesh transform buffer]
    Dirty -->|Color, shape settings or dashes| Properties[Property texture: seven pixels per shape]
    Mesh[Cached mesh and vertex coordinates] --> Vertex[Vertex shader]
    Transform --> Vertex
    Properties --> Vertex
    Vertex --> Fragment[Fragment shader: coverage and color]
    Fragment --> Output[Depth, blending and viewport output]
```

Each property-texture pixel stores four floating-point numbers. The seven pixels
hold colors, shape settings, gradients, dashes and LOD settings. LOD means choosing
a simpler mesh when a shape occupies less screen space. Custom shader data uses
separate optional textures.

Mold groups shapes that can render together into batches. Each batch owns a
`MultiMeshInstance3D`, a `MultiMesh`, and a material. Shapes need compatible
meshes, blend modes, render states, and custom materials to share a batch.
Colors, gradients, dashes, and transforms can differ within that batch.
See [batching](batching.md) for the settings that affect this.

In batched rendering, transforms are sent through Godot's bulk MultiMesh buffer,
so Mold can update a whole batch without making a separate engine call for every
shape. NativeCompatible transparency instead retains a RenderingServer instance
RID per shape, with individual transform and bounds updates. This lets Godot sort
Mold shapes together with ordinary transparent objects without a MeshInstance3D
node per shape. See [transparent ordering](transparent-ordering.md).

The other shape properties live in a floating-point texture. The shader reads the
entry belonging to each shape. This is how differently colored or dashed shapes can
share the same material. The [custom-material guide](custom-materials.md) lists
the layout if you need to read it in your own shader.

Generated meshes are cached and can be shared by several batches. Built-in
shaders are also reused when their blend, depth, stencil, and face-culling
settings match.

## Geometry and appearance

The eight 2D shape families all start with the same quad. The fragment shader
calculates which pixels belong to the shape using a signed-distance function
(SDF). It also handles rims, dashes, and smooth edges. `High` local
anti-aliasing is the default; `Medium` and `Off` reduce the shader work.

3D shapes use meshes generated at runtime. Some shapes also change their
vertices in the shader. For example, capsules can change height while keeping
their caps round, without generating a separate mesh for every height.
CPU polylines have their own generated stroke meshes. GPU polylines instead
expand fixed carrier meshes from point and segment textures in a spatial shader.
Their streams belong to the world and are cleaned up with it. See
[GPU polylines](gpu-polylines.md) for backend selection and streaming updates. See
[mesh generation](mesh-generation.md) for the cache and shape details.

Mold starts by converting the colors you supply from sRGB to linear RGB.
Oklab gradients take an extra conversion through Oklab for the blend. Mold
converts the final output back to sRGB when the renderer needs it.
This keeps ordinary colors similar across renderers, although HDR emission and
advanced blending can still look different in Compatibility. See
[blending](blending.md) for those differences.

## Depth and transparency

Mold renders into the scene viewport, using Godot's cameras, visual layers, and
depth buffer. `MoldRenderState` controls how a batch interacts with them.
Godot exposes three depth-test choices through this rendering path:
`LessEqual`, `Greater`, and `Always`. Stencil reads use the transparent pass,
even for a shape whose style is otherwise opaque.

`NativeCompatible` lets Godot sort transparent shapes with ordinary scene objects.
The Batched mode does not sort individual shapes within a MultiMesh, so overlapping
transparent shapes can change appearance with the camera. Use that mode when its
lower submission cost suits the scene, or consider OIT for overlapping layers.
Custom shaders still need the correct transparency and LOD behavior.

## Authoring in the editor

The authoring names distinguish geometry from its engine integration:

| Geometry | World node | Native UI Control |
| --- | --- | --- |
| Primitive | `MoldPrimitive3D` | `MoldPrimitiveControl` |
| Polyline | `MoldPolyline3D` | `MoldPolylineControl` |
| Curve | `MoldCurve3D` | `MoldCurveControl` |
| Polygon | `MoldPolygon3D` | `MoldPolygonControl` |

Use `MoldUiLayer` and `MoldUiHandle` for a script-owned group of native UI
elements. See [UI rendering](ui-rendering.md) for supported geometry and lifecycle.

`MoldPrimitive3D`, `MoldPolyline3D`, `MoldCurve3D`, and `MoldPolygon3D` let you
author retained shapes in the editor. Each node registers with the automatic runtime for its scene
or `SubViewport`, then updates its rendering data when its resources or transform
change. It releases its rendering resources when it leaves the tree.

Polyline and Polygon authoring nodes have no `_Process` callback. Transform and
visibility notifications include changes inherited from parents. Polygon resource
edits and `Refresh()` calls are combined into one deferred rebuild after the current
operation (GDScript: `refresh()`). Removing and re-adding a node, or moving it to
another viewport, reconnects it to the appropriate runtime. The shared runtime
continues to process rendering; this avoids a separate frame callback per authoring
node.

Editor previews use cached meshes and the same shader logic as runtime rendering.
The preview child is internal and is not saved into your scene.

## Native UI

`MoldControl` and its shape, polyline, curve and polygon subclasses render through
native CanvasItem meshes, independently of `MoldWorld`. Both ports share a canvas
submission helper and shader evaluators. C# UI classes are in `Mold.UI`.
`MoldUiLayer` owns native Controls through generation-checked `MoldUiHandle`s.
The [UI guide](ui-rendering.md#how-ui-data-reaches-the-shader) follows mesh coordinates,
per-control properties and path textures into the shader. It also covers sizing,
clipping, editor point tools and retained drawing.

## Finding your way around the source

The runtime separates these responsibilities:

| Folder | Responsibility |
| --- | --- |
| Core | Context, owned/shared runtime lifetime, world, handles, settings, statistics |
| Geometry | Shape/dash descriptions, polygon snapshots, C# geometry stores and handles, GDScript path objects |
| Styling | Style, render state, material identity |
| MeshGeneration | Mesh keys/cache/buffers/factory and primitive generators |
| Rendering | Batches, packing, uploads and engine draw submission |
| Components | Immediate coordination and curve sampling; GDScript curve streams |
| Authoring | Scene nodes and editable Resources |
| UI | Native Controls, retained UI handles and canvas rendering |
| oit, gpu_lod | Compositor rendering and GPU visibility work |

The C# runtime uses type filenames for these responsibilities. The GDScript
runtime uses snake_case files and typed packed arrays. Its primitive mesh builders
live on the mesh cache; C# separates them into static generator classes.

The internal world (`MoldWorld` in C#, `mold_world.gd` in GDScript) is a `Node3D`
and owns its scene lifecycle callbacks. Authoring Resource
classes live under Authoring. Rendering uses MultiMesh transforms and floating-point
property textures. C# batches mark changes dirty for renderer sync; GDScript writes
its packed arrays directly.

Polygon ear clipping uses `Geometry2D.TriangulatePolygon`. Immediate coordination
uses viewport-owned driver nodes. C# frame structs share generation-checked state;
GDScript uses a reusable recorder and explicit state restoration. Compositor OIT
scripts support both language ports.

## Working with the runtime

The C# port targets .NET 8 and uses Godot's `Vector2`, `Vector3`, `Quaternion`,
`Color`, and `Transform3D` types. Most of the API lives in `Mold`. The `Radius`
and `Diameter` helpers live in `Mold.MoldMath`, so you can import them only when
you want those names in your code.
