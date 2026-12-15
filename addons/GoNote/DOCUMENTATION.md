# Mold Godot

[![Discord](https://img.shields.io/badge/Discord-Join%20the%20community-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/aT7PgZzarf)
[![X](https://img.shields.io/badge/X-%40justdkliao-000000?style=flat-square&logo=x&logoColor=white)](https://x.com/justdkliao)
[![Bluesky](https://img.shields.io/badge/Bluesky-chosenconcept.dev-0285FF?style=flat-square&logo=bluesky&logoColor=white)](https://bsky.app/profile/chosenconcept.dev)

A **real-time vector graphics library** for Godot focusing on customizability and performance.

<img width="570" height="234" alt="Mold Godot demo" src="docs/images/mold-godot-demo.gif" />

Mold is a real-time vector graphics library for Godot, it is designed with a focus on
customizability and high performance.

This library was originally created for the upcoming game
[Autopanic](https://store.steampowered.com/app/1274830/Autopanic/), but was proven too useful
to keep to my own and so a standalone package was created.

The parallel GDScript/C# setup is temporary because code signing on macOS is a hassle.
That said, I would still like to move to a GDExtension-based setup in the future to
make maintenance easier. Each port directory is also a runnable Godot project, checking out
the sample scenes should give you a good idea on how it can be used.

For the biggest showcase so far, check out this [miniature Outer Wilds](https://dkliao.itch.io/mini-outer-wilds) I made with Mold.

<img width="3840" height="2160" alt="MoldTown" src="docs/images/mold-town.png" />
<img width="3840" height="2160" alt="MiniCity" src="docs/images/mini-city.png" />
<img width="1920" height="924" alt="Mold Godot showcase" src="docs/images/mold-godot-showcase.png" />

## Features

- Abundance of 2D/3D geometry primitives. If it's not in here, just tell me the name I'll add it in!
- Capable of creating rounded 3D geometry, and can cheaply create different primitives by deforming through vertex shader.
- Author built-in primitives with `MoldPrimitive3D`, with dedicated polyline, curve, and polygon authoring types.
- Polygon with arbitrary vertices color interpolation, using `MoldPolygon`, with GPU backend available for cheap animating.
- `MoldPolyline` and `MoldCurve`, with GPU backend available for cheap animating and dashed visual support.
- A nice code centric API to create geometry so you don't need to leave your IDE to make asset, and no Node overhead is needed so it can run blazingly fast.
- Utilizes MultiMesh for efficient rendering.
- Abundance of color blending mode for all 2D/3D geometry primitives, and supports Oklab colorspace blending.
- Optional order-independent transparency for overlapping transparent shapes, with multiple backend available (Does not support Compatible).
- Automatic LOD with dithering cross fade available for 3D primitives, also with CPU/GPU backend to choose from.
- Designed around retained mode, but immediate mode API is also available with editor preview support.
- Performant by default, with a lot of knobs to twist to suite your need.
- Custom shaders, depth and stencil controls, and plenty of performance settings to suit your project.
- Built-in procedural paint/pencil stroke visuals.

## Requirements

| Requirement | Support |
| --- | --- |
| Godot | 4.7 or newer; .NET build required for the C# port |
| .NET | .NET 8 SDK (C# port only) |
| Renderer | Forward+, Mobile, or Compatibility |
| Addon dependencies | None |

The C# runtime and examples require a Godot .NET project. Build the addon
assembly before using its global C# classes in scenes.

Compatibility uses a different color-output path. HDR and some blends can look
different there; see [rendering backends](docs/rendering-backends.md).

## Getting started

### 1. Install the addon

| Port | Editor | Web export | API style |
| --- | --- | --- | --- |
| GDScript | Standard or .NET Godot | Yes | `snake_case` |
| C# | Godot .NET | No | `PascalCase` |

Install only one port in a project. Both release archives install to
`addons/mold` and intentionally expose the same global Godot class names.

Copy the selected port's `addons/mold` directory into the consuming project's
`addons` directory. When using the C# port, ensure the project includes the
copied source files, then build once.

Enable **Mold** under **Project Settings > Plugins** to register the custom
selection-bounds gizmo. The plugin does not install an autoload or change
project settings, and the runtime API remains usable when the editor plugin is
disabled.

### 2. Author shapes in the editor

The simplest way to try Mold is with `MoldPrimitive3D`:

1. Add `MoldPrimitive3D`, `MoldPolyline3D`, `MoldCurve3D`, or `MoldPolygon3D` under the scene or target `SubViewport`.
2. Configure the primitive, path, curve, or polygon geometry, style, and optional render state in the Inspector.
3. Use each node's transform for placement and scale.

The nodes automatically join the context owned by their current scene or
`SubViewport`. Registration is deferred until scene setup is complete, and a
node moved between lifecycle containers releases its old handle before joining
the new one. Editor previews update when descriptors or transforms change;
runtime rendering still uses retained `MultiMesh` batches.

`MoldPolyline3D` exposes a `MoldPolylineResource`; each owned point record
authors local position, tint, and thickness multiplier. Join, cap, closed, miter
limit, geometry mode, and dash settings live on the polyline resource. Geometry is
rebuilt only after an authored resource edit; transforms and visibility update
the retained instance without recreating its path geometry.

### 3. Author shapes in code

For a procedural system, I recommend keeping a `MoldRuntimeInstance`. It gives
that system its own settings and mesh cache, with a clear place to clean up when
the system is done.

Alternatively for a tiny script or quick prototype,
`MoldRuntime.Create(...)`/`MoldRuntime.create(...)` is an easier way to lazily create a
shared runtime. It stays alive when the current scene changes, and everyone shares the
same root-viewport runtime, so remember to release every retained handle. If you
need custom settings on the lazily created shared runtime, call `ConfigureShared(...)`/`configure_shared(...)` before
the first shape is created. For a larger system, an owned runtime is easier to manage.

See each port's README for code examples:

- [GDScript guide](ports/gdscript/README.md)
- [C# guide](ports/csharp/README.md)

### 4. Update or draw each frame

Keep handles for shapes that persist. Move, recolor, or resize them as values
change instead of releasing and recreating them every frame.

For many shapes at once, use the bulk position, color, transform, or line-endpoint
APIs. For content you want to describe again each frame, use the immediate API.
See [using Mold in code](docs/api.md) for the workflow and language examples.

## Shapes and styles

<img width="3840" height="2160" alt="Mold Godot basic shapes" src="docs/images/basic-molds.png" />

Mold provides:

- rectangles, rounded rectangles, and their rims;
- discs, ellipses, and their rims, including angular spans;
- regular and rounded polygons, including rims;
- cuboids, cylinders, and regular prisms, with rounded variants;
- cones, sharp or rounded pyramids with regular 3–128-sided bases, spheres, ellipsoids, capped or uncapped
  hemispheres, capsules, and partial or full tori.

Use `Line2D` / `line_2d` and `Line3D` / `line_3d` for lines with editable
endpoints. Thickness is the full line width.

2D shapes can also face the camera:

- `FaceCamera` turns the shape toward the camera.
- `FaceCameraY` rotates only around world Y, like a Doom sprite.

Built-in styles include opaque, transparent, additive, multiplicative,
subtractive, linear burn, screen, lighten, darken, color dodge, color burn,
dither, and independent single or dual-color evaluation.

`MoldPolyline` draws an open or closed stroke, either flat in local XY or as a
camera-facing ribbon through 3D points. It supports
per-point color and thickness, miter/bevel/round joins, butt/square/round caps,
and solid or dashed strokes. With the CPU backend, unchanged path geometry can
share cached meshes and join compatible batches. Retained GPU paths currently
use separate draws. Handle point setters create a replacement path for that drawing. C# also supports
[reserved geometry-store edits](docs/geometry-storage.md) shared by attached drawings.
`Auto` uses GPU expansion whenever the backend supports the path and material;
explicitly select `CPU` for cached mesh rendering. See
[GPU polylines](docs/gpu-polylines.md).

Both 2D and 3D primitives can use center-distance radial, bounds radial, or
angular dual colors. `DualRadial` uses shape-local distance from the center,
including on rim shapes; `DualRadialBounds` preserves a gradient fitted to each
2D shape boundary. On a torus, bounds radial blends from its inner edge to its
outer edge; other 3D primitives treat it as `DualRadial`. On 3D primitives,
angular color rotates around local Y from +X toward +Z, fitting torus arcs.
Both 2D and 3D shapes can use a directional `DualDirectional`
color fitted to their logical bounds, with a custom axis in world or object
space (world up by default). Linear-light RGB and
[Oklab](https://bottosson.github.io/posts/oklab/) interpolation are available
independently of the blend mode.

## Transparent ordering

Mold starts with `NativeCompatible`, so transparent shapes can sort with ordinary
scene objects. Other modes trade native sorting for fewer draws or different
ways to combine overlapping layers.

I recommend reading [transparent ordering](docs/transparent-ordering.md) before
changing this setting. The [performance guide](docs/performance.md#transparent-ordering)
explains the cost of each choice.

## Paint, pencil and custom materials

Mold supports custom materials, and provides a [procedural paint](docs/procedural-paint.md)
and a [procedural pencil](docs/procedural-pencil.md) by default to create
stylized appearances for shapes. They are also useful references when creating
your own materials.

Register a `ShaderMaterial` with a Mold context, then use the returned
`MoldMaterialHandle` with a custom style. Reuse the handle for shapes that should
share the material.

Writing your own effect needs some shader experience. The
[custom-material guide](docs/custom-materials.md) gives you a starting point, including
the [Perlin dissolve example](docs/custom-materials.md#example-perlin-dissolve)
with a shared material and independently animated per-shape shader data.

## Rendering game UI with Mold

Use native `MoldPrimitiveControl`, `MoldPolylineControl`, `MoldCurveControl`, and
`MoldPolygonControl` nodes inside Godot's Control/CanvasLayer hierarchy. The
`MoldUiLayer` retained API creates ordered native graphics. Both ports support
native layout, clipping, tint, gradients, Paint and Pencil; C# UI types live in
`Mold.UI`. The UI Showcase includes a scene-authored speedometer and needs no HUD
camera. See [UI rendering](docs/ui-rendering.md) for setup and current limits.

## Examples

The example scenes are the easiest way to learn how Mold works.
Open the repository in Godot and run one of these scenes:

- **Playable Showcases** — playable examples made with **only** Mold, this is to show the extreme case of what you can do with just Mold (Not really what I expect you to do but you do you!):
  - Earth - an Earth render that contains the places I've traveled to before!
  - RTS - a small scene with sci-fi ish visual where you can command units to move around.
  - Flight - a small ocean scene to fly around, fake planar reflection worked pretty well here!
  - Racer - a Virtua Racing and Fast Fusion inspired antigravity racer with phase pads and boost.
- **Mold Features All in One** — the all-in-one scene showing the most prominent
  mold features.
- **Mold Paint and Pencil** — demonstrates procedural paint and pencil appearances across 2D and 3D shapes and curves.
- **Normal Visualization** — checks generated mesh normals with colors and
  direction lines.
- **Order Independent Transparency** — sample scene to test native/weighted/AdaptiveVoxel transparent sorting behavior.
- **Render State** — shows depth testing, depth writes, stencil masks, and
  writing stencil when the depth test fails.
- **Immediate API** — a solar system drawn entirely with the immediate API.
- **UI Showcase** — a speedometer, motion tracker, compass, and weapon wheel over
  a moving 3D scene.
- **Polyline Backend** — an animated wave field with Auto/CPU switching,
  adjustable line count, and timings.
- **Performance Test** — tests how Mold scales as the shape count increases.
- **Frustum Culling** — compares no culling, batch bounds, CPU frustum tests,
  and automatic GPU culling.
- **Automatic LOD** — shows how mesh detail changes with screen size.
- **Mold Logo** — the scene used to render the mold logo!
- **Release Showcase** — the trailer, rendered directly from this scene.

## Documentation

Start with the [guide map](docs/index.md), or go straight to a topic:

- [Using Mold in code](docs/api.md)
- [Performance](docs/performance.md)
- [Architecture](docs/architecture.md)
- [Batching, culling, and LOD](docs/batching.md)
- [Bulk position updates](docs/bulk-position-updates.md)
- [Performance test metrics](docs/performance-metrics.md)
- [Blending and render state](docs/blending.md)
- [Custom materials](docs/custom-materials.md)
- [Mesh generation](docs/mesh-generation.md)
- [GPU polylines](docs/gpu-polylines.md)
- [Curves](docs/curves.md)
- [Arbitrary polygons](docs/polygons.md)
- [UI rendering](docs/ui-rendering.md)
- [Rendering backends](docs/rendering-backends.md)
- [Third-party notices](THIRD_PARTY_NOTICES.md)

## Community

Join the [Mold Discord server](https://discord.gg/aT7PgZzarf) for
questions, feedback, and discussion.

Or maybe follow me DK Liao on [X](https://x.com/justdkliao) and
[Bluesky](https://bsky.app/profile/chosenconcept.dev).

Share what you make with `#MadeWithMold`. I'd love to see it!

## License

Mold Godot is proprietary software. No rights are granted without a separate
written agreement or written permission from DK Liao (Chosen Concept). See the
[proprietary license](LICENSE.md) for the complete terms.

## Third-party software

Runtime mesh-generation ideas are adapted from MetaMesh. See
[Third-party notices](THIRD_PARTY_NOTICES.md) for attribution and license
terms.
