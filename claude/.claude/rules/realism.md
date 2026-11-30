---
paths:
  - "**/*.{wgsl,glsl,vert,frag,vs,fs}"
  - "**/{three,r3f,canvas,scene,scenes,3d,webgl,webgpu,shaders,tsl,nodes}/**"
---

# Realistic rendering

## Values
- Every size, colour, roughness and light value comes from a drawing, a supplier sheet or a measurement, never from tuning by eye. A number without a source: ask.
- Roughness from the supplier's gloss (GU at 60°), converted for GGX.
- Colour fidelity beats contrast: a finish in shadow still reads as its swatch.

## Geometry
- No sharp boxes, no drawn outlines. Every edge gets a radius (2 mm unless the drawing gives one), so light gives it a highlight and a shadow side.
- The bevel sits inside the drawn size, with one segment. More segments smooth the face normals into the edge.
- A non-uniformly scaled or instanced box keeps its box and bends the normal near the edge in the shader. Rounded geometry deforms under the scale.
- UVs in real units, so a texture keeps its real size on every part. An extruded side wall runs U along the outline's arc length.

## Materials
- A normal map only from a real surface structure, never derived from the colour print: that embosses stripes and veins as grooves.
- Relief stays at its real depth (a press plate is 0.1 to 0.2 mm). Scale the normal map down to match.
- A normal map on a scaled instance needs a tangent frame in real units.

## Light and shadow
- One neutral, low-contrast HDRI plus one directional key light. No ambient, hemisphere, point or spot lights.
- Measure the HDRI: a top gets at most the light of a front, an underside less. Dim its ceiling and floor until it does.
- Tone mapping is Khronos PBR Neutral. ACES shifts hues, AgX desaturates.
- Darkening under an overhang and towards the floor comes from `aoNode` as a function of position. No SSAO or GTAO.
- The shadow camera fits the casters plus the filter's reach, normal bias one texel. No VSM, its blur removes the contact shadow.
- Ground contact from an invisible floor with `ShadowNodeMaterial`.

## Image
- MSAA only. SMAA or FXAA on the final image softens texture grain.
- The background is part of the rendered image, mixed in by coverage after tone mapping, so a snapshot carries it.
