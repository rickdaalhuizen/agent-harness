---
paths:
  - "**/*.{wgsl,glsl,vert,frag,vs,fs}"
  - "**/{three,r3f,canvas,scene,scenes,3d,webgl,webgpu,shaders,tsl,nodes}/**"
---

# Three.js / R3F on WebGPURenderer + TSL

Three.js owns the GPU, React owns the tree, per-frame numbers are math on refs or TSL on the GPU.

## Renderer and shaders
- Always `WebGPURenderer` and TSL. Import from `three/webgpu` and `three/tsl`, never from `three` alone. Canvas: `gl={async (props) => { const r = new WebGPURenderer(props); await r.init(); return r }}`, plus `extend(THREE)` with `three/webgpu` so JSX resolves to node materials.
- Shaders are TSL node graphs on node materials (`MeshStandardNodeMaterial` etc.): `colorNode`, `positionNode`, `normalNode`, `fragmentNode`. No GLSL, `ShaderMaterial`, `RawShaderMaterial` or `onBeforeCompile`, they don't run on this renderer.
- Build the node graph once. Per-frame values are `uniform()` nodes whose `.value` you set in `useFrame`. Reassigning a `*Node` or setting `material.needsUpdate` recompiles. Time comes from the TSL `time` node, not a JS uniform.
- Drei components built on GLSL `ShaderMaterial` or `onBeforeCompile` (`shaderMaterial`, `MeshTransmissionMaterial`, `MeshReflectorMaterial`, ...) render nothing here. Check a Drei component's source for GLSL before using it.
- Postprocessing: Three's TSL pipeline (`pass(scene, camera)` plus nodes from `three/addons/tsl/display/`). Not `@react-three/postprocessing`, it is WebGL-only.
- WebGPURenderer falls back to its WebGL2 backend without WebGPU. Compute is limited there, so test any compute path with `forceWebGL: true` too.
- Shader errors only show at runtime: after a TSL change, read the browser console via `mcp__chrome-devtools__list_console_messages` before reporting done.

## Library, not hand-written
- Renderer, pipelines, shadows, color management, frustum culling: Three.js. No raw WebGPU calls next to it.
- Loading: Drei `useGLTF`, `useKTX2`, `useTexture`. A new GLB becomes a typed component via `pnpm dlx gltfjsx <file>.glb --types`.
- Controls, raycast acceleration: Drei `CameraControls`/`OrbitControls`, `Bvh`.
- Math types: Three's `Vector3`, `Quaternion`, `Matrix4`, `MathUtils`, `Ray`, `Plane`, `Box3` on the CPU, TSL math nodes on the GPU. No second math library.

## Math on refs, not components
- Anything that changes per frame: mutate refs or `uniform().value` inside `useFrame((state, delta) => ...)`. Never React state, props or a re-rendering store subscription. Read stores with `useStore.getState()` inside `useFrame`.
- Per-frame code allocates nothing: no `new`, object/array literals, closures, spread or `.map`/`.filter`. Scratch objects live at module scope (`const _v = new Vector3()`) and every Three method with a `target` argument gets one.
- Motion uses `delta`: `MathUtils.damp`, or maath `easing.damp3`/`dampQ` when the project has maath.
- Transforms without the scene graph: `Matrix4.compose`/`decompose`. Picking against a ground plane: `Ray.intersectPlane`, not a mesh raycast. Never create an `Object3D` just to compute a matrix.
- Many identical objects: one `InstancedMesh`. Animated per-instance data for more than ~1000 instances lives on the GPU: `instancedArray()` updated by a TSL compute (`Fn(...)().compute(count)`, `renderer.compute()` in `useFrame`), read with `instanceIndex` in `positionNode`. Fewer or event-driven: `setMatrixAt` plus `instanceMatrix.needsUpdate = true`. Drei `<Instances>` only below ~100 instances that need per-instance events.
- Particles and simulations: TSL compute over `instancedArray()` buffers, not a CPU loop writing a `BufferAttribute`.
- CPU-side dynamic geometry: preallocated `BufferAttribute` with `setUsage(DynamicDrawUsage)`, written in place, `addUpdateRange` plus `needsUpdate`, `setDrawRange` for variable counts.
- Static objects: `matrixAutoUpdate={false}`, and `updateMatrix()` after moving one imperatively.
- Color maps get `colorSpace = SRGBColorSpace`. Normal, roughness, metalness and ORM maps stay linear.
- R3F disposes what JSX creates. Objects passed to `<primitive>` or made with `new` in `useMemo`: dispose them in an effect cleanup.

## Name the cost when adding
- Extra scene render every frame: `CubeCamera`, `Environment` without a finite `frames`, every extra `pass()` in postprocessing. Static scene: `frames={1}`.
- `<Html>` projects and writes to the DOM every frame per instance. More than ~10: draw it in the scene instead.
- Pointer handlers on high-poly meshes: wrap them in `<Bvh>`.

## Stop and ask before
- `frameloop` `always` vs `demand`, postprocessing stack and pass order, shadow technique (realtime, baked, accumulative), physics engine, moving a CPU simulation to compute.
