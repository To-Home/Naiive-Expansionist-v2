# Felt grain overlay

`felt_grain_material.tres` is a screen-reading material overlay. The mesh's normal material renders first; this pass samples that finished colour and adds fine, colourful grain only inside the selected mesh.

## Apply it

1. Keep the object's existing **Material Override** or surface material unchanged.
2. Select its `MeshInstance3D`.
3. Assign `res://shader/felt_grain_material.tres` to **GeometryInstance3D > Material Overlay**.

The included `dummy3d.tscn` example is configured this way.

## Controls

| Control | Effect |
| --- | --- |
| Grain Scale | Speckles per local mesh unit. Higher values produce finer grain. |
| Color Fuzz | Colour-channel variation derived from the rendered source colour. |
| Brightness Fuzz | Small relative value variation. Keep below `0.08` to avoid dirty dark flecks. |
| Overlay Opacity | Blends the complete effect back over the original material. |
| Seed | Offsets the pattern. |

Good starting presets:

| Look | Scale | Color | Brightness |
| --- | ---: | ---: | ---: |
| Fine colourful fuzz | 30 | 0.11 | 0.035 |
| Soft felt | 18 | 0.14 | 0.025 |
| Strong print grain | 45 | 0.20 | 0.06 |

The colour is still read from the rendered material, but the noise field uses object-local 3D coordinates. It therefore moves and rotates with the mesh, requires no UVs, and has no visible projection seams. Its apparent size now changes naturally with camera distance; adjust **Grain Scale** to suit the model's dimensions.

The optimized noise performs one arithmetic vector hash per visible overlay pixel. It has no trigonometric operations, loops, noise textures, or eight-corner interpolation. Subpixel grain automatically fades to prevent shimmering at distance.
