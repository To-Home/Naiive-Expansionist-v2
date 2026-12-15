# Playable scene geometry

Open `earth.tscn`, `rts.tscn`, `flight.tscn`, or `racer.tscn`. Each has a `Geometry` child instancing an editable scene from `authored/`. Open that child scene to edit its Mold nodes, or enable editable children to make per-instance overrides. The C# port has the same hierarchy and assets.

The authored geometry is the source of truth. Playing the example does not regenerate or overwrite it.

| Scene | Authored content |
| --- | --- |
| Earth | Three orbital rings and eleven site assemblies (backing, dot, halo): 36 shapes. |
| RTS | Floor/receiver, grid, pads, two foundries, perimeter lights: 138 shapes. |
| Flight | Water/receiver, shoals, clouds, arches, towers and islands: 109 shapes. |
| Racer | Landscape, island facilities, trees and water receiver: 648 shapes. |

Earth's dense point field, Racer's sampled road/infrastructure, vehicle recipes, unit/buoy spawning, HUD, routes and transient effects remain procedural. These scenes demonstrate a hybrid authoring workflow; there is no node for every road slab, Earth point or trail sample.

## Editing gameplay geometry

- Move a complete `Field/Building*` assembly in RTS. Its `Foundation` size and transform define the navigation footprint; `Body` height defines the occlusion volume. Keep the `Foundation` and `Body` child names. Floor navigation remains on the existing horizontal grid.
- Move a complete `Landmarks/Arch*` assembly in Flight. Its `Frame` radius, location and yaw drive gate detection and the sampled collision arc. Keep the `Frame`/`Pulse` names and the arch upright. Adjust the frame radius and matching visual children together; nonuniform scaling and tilted gates are not supported by the flight simulation.
- Flight towers and islands carry `Obstacle` children with `bounds_size` metadata. Their world bounds drive the existing swept collision checks. Moving/scaling the parent carries the collision volume; edit the bounds metadata when changing the underlying shape dimensions.
- Earth marker positions are read from the authored `Sites` children. Keep their order and `Dot`/`Halo` names: the travel UI uses the existing city order, with Taipei first.
- Racer scenery is grouped into headlands, islands, individual trees, ridges and facilities. These assemblies can be moved, scaled and recolored independently of its procedural road. Keep geometry above the water receiver at Y=-76. Road contacts, pads and progression still share `RacerTrack` as their source of truth.

Geometry and collision/reflection registration are read at scene initialization. Live layout changes during gameplay are not a supported level-editing workflow. Restart the scene after structural edits.

## Rendering and lifecycle

Authored nodes have `RuntimeEnabled` / `runtime_enabled` disabled in the saved scene. `BindGeometry` explicitly binds them to the showcase's owned Mold runtime before gameplay begins, using `BindRuntime` / `bind_runtime`. This prevents a second automatic world and duplicate geometry while retaining normal editor previews.

Nodes marked with `reflected` metadata register retained mirrored copies. The copies remain runtime-only. Racer reflects its authored scenery, larger road/infrastructure pieces, and vehicle body/polygons across a stencil-bounded water surface. Trail/spark/plume effects are not reflected. Its custom source shader uses a stock-shaded, darkened reflection approximation.

Custom materials are registered once per authored material resource and borrowed by the bound nodes. Freeing or rebinding one node releases its geometry, not that shared registration. The showcase owns runtime/material lifetime. Compatibility uses batched transparency for reflected geometry to stay within its instance-uniform limits.

## Validation

`python3 tools/run_playable_showcase_tests.py --capture --reflections --renderers mobile,gl_compatibility` checks both Godot ports, gameplay, scene captures and RTS/Flight/Racer stencil isolation. The GDScript authoring probe edits building and obstacle placement before initialization and checks owned-world bindings, material sharing and teardown. C# contracts also cover explicit authoring bindings.
