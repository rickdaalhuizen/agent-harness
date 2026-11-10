---
name: performance
description: Measure frame time on a fixed workload, find the bottleneck, try one change at a time, keep only what is faster.
argument-hint: "[url] [target Hz, default 60]"
disable-model-invocation: true
allowed-tools: mcp__chrome-devtools__navigate_page mcp__chrome-devtools__evaluate_script mcp__chrome-devtools__take_screenshot mcp__chrome-devtools__list_console_messages mcp__chrome-devtools__performance_start_trace mcp__chrome-devtools__performance_stop_trace Bash(git stash create) Bash(git checkout *) Bash(pnpm *)
---

Input: $ARGUMENTS

One number decides: `ms`, mean frame time over 300 fixed-step frames. Done when `ms` ≤ 1000 / target Hz.

## Setup
- URL: the argument. None: the `preview` script on a production build, else `dev`, and say which.
- No `window.__r3f`: add `Object.assign(window, { __r3f: state, __THREE: THREE })` to the Canvas `onCreated` (`THREE` from `three/webgpu`). Remove it at the end.

## Measure
`navigate_page` to reload, then `evaluate_script`, 3 times. The fixed step makes every run render the same frames, and waiting on the GPU queue keeps vsync out of the number.

```javascript
async () => {
  const s = window.__r3f, gl = s.gl, q = gl.backend.device.queue;
  s.setFrameloop("never");
  let t = s.clock.elapsedTime, total = 0, cpu = 0, max = 0;
  for (let i = 0; i < 360; i++) {
    const a = performance.now();
    s.advance((t += 1 / 60));
    const b = performance.now();
    await q.onSubmittedWorkDone();
    const c = performance.now();
    if (i >= 60) { total += c - a; cpu += b - a; max = Math.max(max, c - a); }
  }
  s.setFrameloop("always");
  const r = (x) => Math.round(x * 100) / 100;
  return { backend: gl.backend.isWebGPUBackend ? "webgpu" : "webgl2", ms: r(total / 300), cpuMs: r(cpu / 300), maxMs: r(max) };
}
```

`backend` is `webgl2`: you are measuring the fallback, stop and report.

## Bottleneck
- `cpuMs` ≥ 70% of `ms`: CPU. One trace around a run, name the top self-time function with file:line.
- Otherwise run once with `s.setDpr(s.viewport.dpr / 2)` before the loop. `ms` drops ≥ 40%: pixels (fill rate, fragment shaders). Less: geometry or compute.
- `maxMs` > 3× `ms`: a pipeline compiles mid-run. Precompile with `await s.gl.compileAsync(s.scene, s.camera)` at load.

## Loop
1. `git stash create`: its hash, or `HEAD` if it prints nothing, is the snapshot.
2. One change aimed at the bottleneck.
3. Measure 3 runs, `take_screenshot`, `list_console_messages`.
4. Keep when the slowest new run beats the fastest old run, the screenshot shows the same scene, and there are no new console errors. Otherwise `git checkout <snapshot> -- <changed files>` and delete files the change created.

Stop at the target, or after 3 reverts in a row.

## Output
| Change | ms before → after | Kept |
| --- | --- | --- |

Then the bottleneck in one line, and the `onCreated` line removed.
