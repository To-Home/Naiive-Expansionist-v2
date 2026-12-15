# Mesh generation and caching

Mold generates meshes when it needs them, then keeps them around for reuse.
Many shapes can share one mesh even when their sizes are different. This saves
CPU work, but keeping more mesh variants also uses more memory.

## What needs a different mesh

All eight 2D shape families share a quad. The shader uses each shape's data to draw
its outline, corners, rim, and angular span, so those edits do not generate a
new mesh.

3D shapes use generated `ArrayMesh` geometry. Their detail level and features
such as prism side count or hemisphere caps decide which mesh they need.
Rounded cuboids, cylinders, prisms, and pyramids share a rounded template per
detail level (and side count for prisms and pyramids). Their dimensions and roundness are per-instance
shader data, so differently proportioned shapes can share the same mesh and batch.

Resizing a rounded 3D shape with `SetShape`/`set_shape` preserves circular fillets
without generating a new mesh or moving between batches while topology stays
the same. `SetScale`/`set_scale` stretches the resulting geometry, including its
fillets. Switching between zero and positive roundness selects a different
mesh: unrounded shapes keep their inexpensive topology. Changes to detail or
prism/pyramid side count can also select another mesh.

## Lines

Rectangle lines place the shared quad between two local XY endpoints. Cylinder
lines align a cylinder between two local 3D endpoints. Thickness is the full
width of the line, so a cylinder line's radius is half its thickness.

Moving endpoints changes the line's transform. Rounded cylinder lines also
update their per-instance fillet radii, preserving round ends as their length
changes while continuing to share the same rounded cylinder template.

## Rounded shapes

Rounded pyramids combine flat face interiors, cylindrical edge strips, and
spherical corner patches. The shader insets the faces and sets the fillet radius
to roundness times the inradius; roundness 1 produces the inscribed sphere.
Side count and detail select the template, while dimensions and positive
roundness reuse it.

Rounded cuboids are built from six subdivided faces, with connected rounded
edges and corners. The corner radius is shared across all three axes and is
limited to a quarter of the shortest dimension. Rounded cylinders and prisms
limit their end radius to half the shorter dimension. At maximum roundness,
the straight body or flat cap can collapse; the shared topology remains valid.

`MoldShape.Detail` controls how many subdivisions these curves use. Higher detail
looks smoother up close, at the cost of more vertices and triangles.

You can vary roundness smoothly. Mesh detail controls the number of vertices in the template.

The templates encode a reference offset of `0.25`. Rounded cuboids, cylinders,
and prisms use deformation kind `3`, with normalized radii in `shape_data.yzw`.
Rounded pyramids use kind `4`, with roundness, height/diameter, and
`cos(pi/sides)` in those fields instead. The vertex shader selects the matching
deformation to reconstruct positions and normals.
`CUSTOM0.xyz` preserves the reference direction without normal compression.
UVs remain attached to the reference template as dimensions and roundness change;
their spacing follows the template rather than the physical distance across the finished surface.

Custom materials must call the rounded-primitive deformation helper. Code that
reads a rounded mesh's CPU vertices receives the template, not the final shape.
See [custom materials](custom-materials.md#rounded-3d-primitives).

## Spheres, hemispheres, and capsules

Spheres start as an icosahedron and subdivide its triangles. The five detail
levels produce 20, 80, 320, 1,280, and 5,120 triangles. This spreads triangles
more evenly than a sphere built from latitude rings, which bunch up at the
poles.

Hemispheres and capsules use latitude rings because they need a clean equator
or separate caps. Capsules share one mesh per detail level. The vertex shader
extends the middle while keeping both ends spherical, so each height and radius
does not need its own cached mesh.

## Tori and billboards

Tori share meshes by detail level, with separate variants for complete tori and
partial arcs. The shader applies the major radius, tube thickness, and angular
range; partial tori also need end-cap geometry. Different partial spans can
reuse the same partial-torus mesh.

Billboarded 2D shapes keep the shared quad and turn it toward the camera in the
vertex shader. Camera-facing rectangle lines keep their endpoints in place and
turn their width toward the camera.

## Polylines

CPU polylines generate stroke meshes from their paths. Reusing unchanged geometry
shares its cached mesh. Handle point setters create a replacement path for that
drawing. In C#, reserved geometry-store edits instead update shared geometry
and advance its revision; retained drawings refresh on synchronization. See
[reserved geometry](geometry-storage.md) for that lifetime and allocation contract.
Moving or recoloring the whole handle reuses the path and mesh.

With `Auto`, supported paths use GPU expansion instead. For frequently changing
points, a GPU stream avoids rebuilding stroke meshes. See [GPU polylines](gpu-polylines.md).

## Managing the cache

Mold keeps meshes that are still in use, plus a limited number of unused meshes
in case you need them again. `RetainedUnusedMeshCount`/
`retained_unused_mesh_count` defaults to `64`. When that limit is exceeded,
Mold drops the least recently used spare meshes.

Use `MoldContext.Prewarm(...)`/`prewarm(...)` before a busy frame to generate the
shapes you expect to need. Prewarmed meshes are still subject to the unused-cache
limit. `ClearUnusedMeshes()`/`clear_unused_meshes()` drops meshes that no shape
currently uses.

Mesh-generation work is adapted from Keijiro Takahashi's MetaMesh. See the
[third-party notices](../THIRD_PARTY_NOTICES.md) for attribution.

Ellipsoid shares Sphere meshes at each detail level. Ellipse and EllipseRim use
the shared 2D quad; dimensions, thickness, and angles do not create mesh variants.
