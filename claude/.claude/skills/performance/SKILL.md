---
name: performance
description: Measures the performance impact of a change, or finds and fixes a bottleneck: web, React, Three.js/R3F/WebGPU, and Rust (wgpu, naga).
argument-hint: "[optimize] [url]"
disable-model-invocation: true
allowed-tools: mcp__chrome-devtools Bash(git stash *) Bash(pnpm *) Bash(adb devices) Bash(cargo bench *)
---

Input: $ARGUMENTS

- Never claim an impact you didn't measure. Before and after use the same build, page, device and workload.
- Default: compare the working tree with `HEAD` (`git stash push -u`, measure, `git stash pop`, also when something fails). Report each metric before → after and flag every regression.

## Browser
- Measure a production build (`build` + `preview`) when the project has one.
- Real device first: if `adb devices` lists one, ask me to connect the Chrome DevTools MCP to it.
- No device: emulate a 4x CPU slowdown on a tablet (1180x820 @2x) and a phone (390x844 @3x), with load metrics also on Slow 4G. Call 3D numbers a lower bound, because the GPU can't be throttled.
- 3D: 300 fixed-step frames after 60 warm-up frames, with the app's own loop paused and a GPU wait per frame (WebGPU `device.queue.onSubmittedWorkDone()`, WebGL a 1px `readPixels`).
- 3D report: mean, p95, worst frame and CPU share. Target: mean ≤ 16.7 ms, p95 ≤ 33 ms.
- Web and React: a trace with reload for LCP, CLS and TBT, and one per key interaction for INP.
- 5 runs per side, alternating A, B, A, B so drift hits both, report the median and the spread. A difference smaller than the spread is "no measurable difference".

## Rust (wgpu, naga)
- The repo's criterion benches: `--save-baseline before` on `HEAD`, `--baseline before` on the change. Criterion's confidence interval decides.

## Optimize
- Find the bottleneck first and name it with evidence.
- 3D: CPU share ≥ 70% is CPU; halving the DPR drops ≥ 40% is pixels; a worst frame > 3x the mean is a shader compile (precompile with `compileAsync`).
- Web: the top long task, with file:line. Rust: profile the bench and name the hottest function.
- Then one change at a time, with the expected gain and any visual impact. Wait for my OK, measure, and I decide to keep or revert.
- Never lower visual quality on your own. Offer it as an option with the measured gain and a before/after screenshot.
- Remove any debug hooks you added.
