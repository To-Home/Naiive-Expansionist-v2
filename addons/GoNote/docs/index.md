# Mold guide

Start with the part you want to make. The guides explain the usual workflow
first, with shader and performance details nearby when you need them.

## Getting started

- [How Mold fits together](architecture.md)
- [Use Mold in code](api.md)
- [Draw native UI and HUDs](ui-rendering.md)

## Shapes and paths

- [Understand mesh reuse](mesh-generation.md)
- [Fill your own outlines](polygons.md)
- [Create and edit curves](curves.md)
- [Dash polylines and curves](dashed-paths.md)
- [Animate many path points](gpu-polylines.md)
- [Reserve C# geometry and drawing storage](geometry-storage.md)

## Colors and materials

- [Choose blending, gradients, and depth](blending.md)
- [Add paint marks](procedural-paint.md)
- [Add pencil and paper](procedural-pencil.md)
- [Write a custom shader](custom-materials.md)

## Rendering and performance

- [Choose a rendering setup](rendering-backends.md)
- [Handle overlapping transparency](transparent-ordering.md)
- [Understand batches, culling, and detail](batching.md)
- [Move many shapes together](bulk-position-updates.md)
- [Choose settings worth measuring](performance.md)
- [Read timings and run benchmarks](performance-metrics.md)

## Engine setup

- [Installation and project setup](../DOCUMENTATION.md)
- [GDScript examples](../ports/gdscript/README.md)
- [C# examples](../ports/csharp/README.md)
