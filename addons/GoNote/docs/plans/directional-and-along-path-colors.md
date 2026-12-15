# Directional and along-path color implementation plan

Status: proposed, based on source inspection of MoldGodot (both ports) and MoldUnity. No renderer or inspector implementation is included in this document. Repository paths below are relative to their named repository. Existing uncommitted work must be preserved.

## 1. Behavior and scope

Keep `DualDirectional = 1`. Add `DualAlongPath = 5` (`DUAL_ALONG_PATH` in GDScript), leaving values 0–4 unchanged. The packed mode currently has three bits, so 5 fits without changing the interpolation/space/shape-kind bit positions.

- Directional: project authored local positions onto a direction, fitted to full authored geometry bounds. Object space rotates with the object. World space fixes the axis under rotation; translation does not scroll the colors.
- Along Path: preserve today's normalized cumulative local distance, including the closing segment. Reveal and dashes retain the full-path coordinate. Existing current/rest distance policies remain applicable only to distance-based mapping.
- Curves: use the sampled polyline, including any sampled extrema; do not add analytic curve color evaluation.
- Polygon: retain Single/Directional only, including Outline and Fill And Outline. A shared fill/outline style must produce one spatial mapping. Do not expose Along Path merely because the implementation creates a closed polyline for the outline.
- Ordinary primitives and primitive lines: retain their existing supported modes. Do not extend Along Path to rims or primitive lines in this change.
- Polylines and curves: accept Single, Directional, Along Path. Custom material behavior remains unchanged; do not accidentally reject existing custom GPU-polyline support.
- Native UI: directional evaluation is local/object space only. Along Path has no space or direction controls.

Continue applying endpoint interpolation (Linear RGB/Oklab), emission, point/profile color multiplication, appearance processing, coverage, and blend state as today. A color mapping must not replace UV/path coordinates used by dashes, reveal, Paint, or Pencil.

## 2. Verified code and current gaps

### Shared behavior

Unity `Runtime/Styling/MoldBlendMode.cs` and Godot `Runtime/Styling/MoldStyle.cs` / `runtime/styling/mold_style.gd` define modes 0–4. Style factories, path validators, prepared pools, backend eligibility checks, and authoring normalization currently enumerate Single/Directional explicitly.

Unity `Runtime/Resources/MoldUnity/Shaders/Includes/MoldUnityVertex.cginc` computes directional projection only for non-polylines, then assigns `lineProgress` to every polyline. `MoldUnityGpuPolylinePass.cginc` has two vertex branches assigning progress to `gradientT`, and its color evaluator only recognizes mode 1 as dual-color. Godot `mold_spatial_processors.gdshaderinc` has the same unconditional polyline override. Both UI implementations also use path UV.x for stroke colors.

The color evaluators use a broad `mode >= 2` spatial-radial dispatch. Adding mode 5 requires replacing that with explicit radial/radial-bounds/angular membership so Along Path cannot enter radial evaluation.

`Tests~/Curve/CurveTests.cs` in Unity explicitly verifies opposite colors at equal-height endpoints under the current mode. This is a compatibility contract to transfer to Along Path, not delete.

### Polygon

Unity `MoldUnityPolygonPass.cginc` computes projection from actual local positions and polygon center/half-extents, shared by CPU/GPU paths. Godot `mold_polygon.gdshaderinc` computes normalized UVs but leaves VERTEX in authored coordinates. Its downstream spatial projection still assumes center zero and half-extents 0.5. Fix that assumption; the UV conversion alone does not fix spatial projection.

Godot UI `mold_canvas.gdshaderinc` projects normalized UVs, so diagonal directions on non-square bounds are distorted. `MoldPolygonControl.cs` supplies local vertices and bounds-normalized UVs; its GDScript counterpart needs the same correction. Unity `UI/MoldUIPass.cginc` already has a polygon branch using actual local position and bounds.

Polygon outlines are real closed polylines created by Unity `MoldPolygonComponent.SynchronizeOutline` and Godot `MoldPolygon3D.SyncOutline` / GDScript counterpart. They currently inherit the same style but evaluate it differently from the fill. The new directional path branch resolves that mismatch if both receive the same unpadded contour bounds.

## 3. Runtime API and validation

Add C# `MoldStyle.DualAlongPath(start, end, blendMode, interpolation, emissionStrength)` and GDScript `MoldStyle.dual_along_path(...)`. Add `set_dual_along_path` to the GDScript immediate recorder, following the existing token/state mutation convention. Keep direction/space out of the factory signature.

Update these groups together:

- Unity: `Runtime/Styling/MoldStyle.cs`, `Runtime/Components/MoldStyleDescriptor.cs`, `MoldPolylineComponent.NormalizeStyle`, `Runtime/Core/MoldWorld.cs`, `Runtime/Rendering/MoldStrokePool.cs`, GPU polyline configuration and eligibility.
- Godot C#: `Runtime/Styling/MoldStyle.cs`, `Authoring/MoldResources.cs`, `Authoring/MoldPolyline3D.cs`, `Runtime/Core/MoldWorld.cs`, `Runtime/Rendering/MoldStrokePool.cs`, `MoldGpuPolylineRenderer.cs`.
- Godot GDScript: corresponding style/resource/node/world/GPU renderer files and `runtime/core/mold_immediate_recorder.gd`.
- Keep shape and polygon validators rejecting Along Path; add geometry-specific UI validation, because Unity's current base `MoldGraphic.ValidateStyle` primarily checks material and space restrictions.
- Update `contract/api.json`, synchronized fixtures, examples, docs, error messages, and any sample wrapper factories such as Unity `Samples/Playable Showcases/Shared/SceneRendering.cs`.

Prefer small explicit capability helpers over multiple loosely equivalent lists. A color capability context must distinguish a real polyline/curve from an appearance that happens to use stroke shading.

## 4. Bounds, projection, and invalidation

Cache a dedicated unpadded `ColorBounds` from the full rendered centerline points. For polygons use contour positions. Do not use mesh/culling bounds: GPU polyline bounds include stroke width, miter allowances, and padding, and can be manually replaced through `SetLocalBounds`.

For local center c, half-extents h, and direction d:

```
a = d                                      // Object
// World: transpose of the actual authored local-to-world linear transform
// (not its inverse, and not the billboard replacement transform).
a = transpose(localToWorld.linear) * d      // World
r = dot(abs(a), h)
projection = (a / (2*r), 0.5 - dot(c, a) / (2*r))
t = clamp(dot(authoredPosition, projection.xyz) + projection.w, 0, 1)
```

For a degenerate projected range use `(0,0,0,0.5)`, giving a deterministic midpoint. Normalize/reject invalid direction inputs consistently with existing style conventions. For planar geometry, an axis perpendicular to the plane produces the midpoint.

This is AABB fitting, matching existing directional semantics; it does not guarantee the contour reaches both colors along every diagonal. Exact extrema along the selected axis would be a different normalization policy and is outside this change.

Cache invalidation:

| Mutation | Bounds scan | Projection update |
|---|---:|---:|
| Point positions, topology, curve resampling | Yes | Yes |
| Point colors, thickness, joins/caps, AA, culling padding | No | No |
| Direction or space | No | Yes |
| Rotation/scale/basis in World space | No | Yes |
| Translation | No | No |
| Reveal/dash settings or rest-distance update alone | No | No |

Use existing geometry revisions where possible, with a geometry-position revision if the current revision also advances on color-only edits. For streamed data, calculate extrema during the existing point update traversal. A deferred update must publish matching points/bounds/projection together. `recalculateBounds=false` may skip culling calculations, but must not silently freeze automatic color bounds; document and test this distinction.

Godot C# `MoldMultiMeshRenderer.WriteImmediateProperties` currently caches by shape/style and a polyline boolean. That key is insufficient for geometry-specific projection: add geometry identity/revision and relevant basis, or compute the small projection separately per submission. Apply the same rule to GDScript immediate templates and Unity immediate property reuse.

## 5. Transport and shader changes

Recommended baseline: a dedicated `colorProjection` vec4, with the old `gradient` field retaining direction and packed mode metadata. Avoid overloading custom shader data, dash fields, or LOD/angular fields.

- Unity: extend `MoldInstanceData`, `MoldInstanceProperties` and shader `MoldUnityProperties`/`MoldUnityInstance`, all loaders, native/immediate writers and property uploads. Property stride becomes 128 rather than 112 bytes. Transforms stay separate. Update upload layout tests and all consumers of property stride.
- Godot: append slot 7 to instance data, increasing seven texels to eight; update both renderer writers, texture sizing, native ordering, immediate paths, shader fetch constants, and upload tests.
- GPU polyline/polygon renderers use a projection uniform, bound through their existing parameter/property caches.
- UI: reuse the same mathematical helper; add projection to the Unity UI property record and Godot UI material parameter contract. Update the matching shader record layout. Do not assume Unity's UI record is the same layout as the world record.

Cost: +16 bytes per ordinary instance property record (about 14% of properties, less of total instance storage). This is the simplest consistent layout. Measure upload benchmarks before finalizing; an optional separate stream is a possible optimization, not a prerequisite. Keep gradient differences out of batch/material keys.

Projection at authored centerline positions is the recommended stroke policy: color should be uniform across width and not change as the camera rotates around a billboard. This requires an explicit author-position contract:

- CPU flat mesh: carry the originating centerline position for segment/join vertices. Do not blindly recover it as `vertex - tangent`: `AddSegmentVertex` has endpoint extrusion terms not identical to the position offset.
- CPU billboard: preserve the clipped/authored segment position through billboard expansion; current generic `authorPosition` is not proof of correctness for every branch.
- GPU: use clipped/dash-cut segment endpoints for segment vertices and the owning path point for joins/caps. Update both early-return and ordinary branches of `MoldUnityGpuPolylinePass.cginc`; Godot already returns an `author_position` from `mold_gpu_vertex`, which should be checked for every dash/clip branch.
- Carry this position in a dedicated internal mesh attribute where existing data cannot reliably reconstruct it. Audit mesh layout, UI channel availability, and custom shader contracts before assigning a channel; don't overwrite UVs used for point colors or analytic AA.
- Interpolate the directional coordinate along a segment; joins/caps use the owning endpoint. Keep existing along-path coordinate calculations untouched.

Dispatch explicitly: Single returns primary; Directional uses projection for polygons/paths; Along Path uses existing path progress; radial/angular retain existing evaluation. The shared dual-color fragment blend should accept both modes 1 and 5. Ordinary primitive Directional can retain its current shader calculation in this patch to avoid an unrelated behavioral change.

## 6. Polygon correction and appearance consistency

Godot spatial polygon projection should use actual contour bounds, not the unit primitive defaults. Prefer the same precomputed projection uniform used by paths. Godot UI should project authored local positions instead of normalized UV. Update both C# and GDScript producers even where they share shader text.

Feed the same contour bounds/projection to generated polygon outlines. Test fill, outline, and combined modes with offset, non-square, concave contours. Along Path is intentionally unavailable on the polygon owner; a separately authored closed polyline can use it.

This fixes a visible existing mismatch. Exact preservation of an old polygon's directional fill plus distance-colored outline would require separate fill/outline style overrides; that is outside the proposed feature. Document the correction instead of migrating the whole polygon to Along Path.

## 7. Inspector setup

### Visibility contract

| Context | Offered modes | Direction/space |
|---|---|---|
| Ordinary shape | Existing shape modes | Directional only |
| Primitive line | Single, Directional | Directional only |
| Polygon, any appearance mode | Single, Directional | Directional only |
| Polyline or curve | Single, Directional, Along Path | Directional only |
| UI versions | Same geometry restrictions | Local XY direction; Object (Canvas) label |
| Custom world material | Existing custom controls | No built-in mapping controls |

For either dual path mode show Primary Color, Secondary Color, Style Color Interpolation, Emission Strength. For Along Path label the endpoints Start Color / End Color if practical without renaming serialized fields. Tooltip: “Uses cumulative local distance along the full path. Reveal does not stretch the colors.” Directional tooltip: “Projects across the geometry's bounds; equal projected positions receive equal colors.”

### Unity

Modify `Editor/Inspectors/MoldStyleInspector.cs`:

1. Split current `LinearModes`/`PathColorLabels` reuse into explicit line/polygon and path mode arrays. Path values must be `{0,1,5}`, not popup indices `{0,1,2}`.
2. Replace the `polygon` boolean in `DrawLimitedStandard` with a clear geometry capability/context argument, or delegate to a common color-controls helper receiving allowed enum values and canvas status.
3. Change the current `if (polygon || canvas)` direction visibility to `currentMode == DualDirectional`, only when the mode is not mixed. This makes world paths expose direction and prevents Canvas Along Path from exposing irrelevant controls.
4. Update `MoldPolylineComponentEditor`, `MoldCurveComponentEditor`, `MoldPolygonComponentEditor`, and `Editor/UI/MoldUiMenu.cs` call sites. Keep appearance context separate.
5. Use SerializedProperty/IntPopup and existing inspector ApplyModifiedProperties ownership to preserve Undo, prefab overrides, and multi-object edits. Rendering the inspector must not normalize or change values.
6. For mixed targets, intersect supported mode values. For a mixed mode selection show common fields and hide mode-specific controls until the user chooses a common mode. Invalid existing values should be shown as unsupported, not silently replaced by the first option.
7. Keep Canvas object-space validation consistent with current runtime behavior; show an explicit Object (Canvas) label and ensure creation/default paths supply Object for directional styles.

### Godot (both ports)

The main custom inspector is GDScript `editor/inspectors/mold_appearance_panel.gd`, synchronized into the C# addon by `tools/sync_editors.py`.

1. Extend `_node_context` with color geometry/capabilities. Do not use `context.path` (also true for rims and polygon outlines) or `linear_color` (also true for primitive lines) to decide Along Path eligibility.
2. Pass explicit IDs `[0,1,5]` into `_choice` for polylines/curves. `_choice` already supports IDs and commits by `get_item_id`.
3. In `_context`, compute allowed color mode intersection across selected owners. Existing AND/OR aggregation for appearance features is not sufficient for color capabilities.
4. Remove `(not context.path or context.polygon)` from directional-control visibility; gate on selected mode and valid geometry. Keep Canvas's existing read-only Object label so a shared resource's World setting is not mutated by a UI inspector.
5. Preserve `_commit`, `_mixed`, `_watch`, binders, and refresh/rebuild behavior. Verify changing mode rebuilds visible fields and Undo restores them.
6. Update fallback resource property lists: C# `Authoring/MoldResources.cs::_ValidateProperty` and GDScript `authoring/mold_style_resource.gd::_validate_property`. Path hints become `Single:0,DualDirectional:1,DualAlongPath:5`; Directional controls are no longer hidden merely because a polyline owns the resource.
7. Resource-only inspectors lack a definitive owner: expose the full style capability set with contextual help, and enforce actual compatibility at the node/runtime boundary. Don't infer a single exclusive owner from the first Changed-signal connection when a resource is shared.
8. Update node reset/normalization checks to accept mode 5 for true paths. Curves inherit the polyline authoring class in both ports. Ensure unsupported mode cleanup does not erase data during mixed-selection inspection.

## 8. Compatibility and migration

Value 1 must continue meaning Directional on shapes/polygons, while legacy path owners used it for distance. Therefore a global enum-value replacement is incorrect.

Recommend an explicit editor upgrade operation, run on legacy projects before adopting the new semantics, with dry-run inventory and owner-scoped conversion:

- Polyline/curve components and UI equivalents with legacy mode 1: set mode 5 to preserve appearance.
- Shapes, primitive lines, polygons: retain mode 1.
- Shared Godot resource used by both path and non-path owners: duplicate/rebind for the path group and change only that copy. Preserve other style/appearance properties and sharing within the converted group.
- Unity: handle scenes, prefabs, nested prefabs, and overrides through editor serialization APIs; report affected assets and avoid opening/saving unrelated assets.
- Godot: handle embedded/external resources, inherited scenes, and owner-local style overrides through resource/scene APIs; test shared-resource cases before bulk save.
- Record migration completion at project scope and make re-running the operation a no-op. Newly authored directional paths must never be reinterpreted as legacy. A missing field or C# initializer alone is not a safe old-versus-new discriminator.
- Do not silently migrate in runtime `SetStyle`, inspector drawing, or resource getters. Code-created styles are explicit: update in-repository path call sites intended to retain distance behavior to `DualAlongPath`; document the same change for external users. Do not blindly rewrite every Directional call because shape calls and new spatial path calls are valid.

If automatic on-load compatibility is required instead, it needs a separately tested owner-level serialization-version design with distinct new-object and legacy-deserialization initialization. This plan recommends the explicit upgrader to avoid that ambiguity.

## 9. OIT, generated shaders, and layout contracts

Godot `tools/generate_oit_shader.py` extracts shared spatial code but explicitly asserts property slots `0123456`. Update that assertion and binding generation for slot 7. `oit/mold_oit_controller.gd` also has 112-byte property slices/default records and material-to-packet packing: update every producer and reader together. Regenerate weighted and AdaptiveVoxel variants for every affected appearance/geometry combination, then run drift checks. Do not edit only generated GLSL output.

Unity needs the new instance field in shared shader loaders used by ordinary and OIT draws, plus the dedicated GPU path/polygon passes and UI record. Trace the current AdaptiveVoxel color-capture/resolve route rather than assuming its compute kernel is the primary color evaluator. Native rendering, preview/picking and custom-material includes must still agree on layouts even if they don't use the projection.

## 10. Verification and delivery order

1. **Contracts and API:** add mode/factories, capability helpers, validators, inspector mode IDs, and CPU projection helper. Test enum value 5 and degenerate/basis math; no shader change yet.
2. **Geometry and transport:** add unpadded bounds, explicit author-position data where needed, projection cache invalidation, and consistent CPU/GPU/UI records. Build all ports and check strides before enabling the new branch.
3. **Rendering:** implement directional paths, preserve Along Path, fix Godot polygons/UI, and align generated outlines; regenerate affected OIT shaders.
4. **Inspector/migration:** complete main and fallback inspectors, owner-scoped upgrader and source/example changes. Migration is a deliverable, not a runtime side effect.
5. **Visual/performance verification:** run focused tests below, then affected broader suites once.

Required regression fixtures:

- U-shaped path: Directional gives matching equal-height endpoint colors; Along Path gives opposite endpoint colors. Unequal segment lengths distinguish true distance from point-index interpolation.
- Straight aligned path: both mappings coincide. Reverse point order: only Along Path reverses spatial distribution. Closed loop: Along Path has its documented seam; Directional does not gain one from point order.
- CPU/GPU, flat/billboard, clipped segments, dashes, all caps/joins, reveal; verify width and camera changes do not alter centerline mapping.
- World/Object rotation, nonuniform scale, translation, degenerate extent, and an axis perpendicular to a planar path.
- Offset/non-square/concave polygons; matched fill/outline colors in world and UI; Godot/Unity parity.
- Streaming point revisions, prepared strokes, immediate alternating geometries, and shared geometry with different transforms; zero allocations after preparation where the API promises them.
- HDR/alpha/Oklab, point/profile multiplication, Paint/Pencil, weighted OIT and AdaptiveVoxel.
- Inspector single/mixed selection, noncontiguous mode IDs, Undo/Redo, prefab/inherited overrides, standalone/shared Godot resources, Canvas controls, and switching geometry/appearance without accidental mode loss.
- Migration preserves old path appearance, leaves shape/polygon modes unchanged, duplicates mixed-use resources correctly, and is idempotent.

Extend existing tests instead of replacing their assertions: Unity `Tests~/Curve/CurveTests.cs`, `Tests~/Polygon`, `Tests~/Canvas`, `Tests~/Oit/InstanceUploadTests.cs`, and `Tests~/PointEditing/InspectorDrawingTests.cs`; Godot contract, curve, GPU-polyline, polygon, UI, and appearance inspector regression fixtures.

Relevant runners: Godot `tools/run_contracts.py`, `run_inspector_tests.py`, `run_gpu_polyline_tests.py`, `run_polygon_tests.py`, `run_ui_tests.py`, `run_oit_tests.py`, and shader-generation checks. Unity `tools/run_curve_tests.py`, `run_polygon_tests.py`, `run_canvas_tests.py`, `run_point_editor_tests.py --inspectors-only`, `run_oit_tests.py`, and appearance tests. Verify the UI assembly is included in the isolated inspector test harness rather than silently skipping UI types.

Completion criterion: explicit, consistent mappings across retained/immediate/prepared, CPU/GPU, world/UI, and appearance/transparency paths; existing path visuals can be preserved by migration; direction controls actually affect every supported Directional path.
