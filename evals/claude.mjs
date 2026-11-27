import { execFile } from "node:child_process";
import { cp, mkdtemp, rm, symlink } from "node:fs/promises";
import { homedir, tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";

const run = promisify(execFile);
const here = new URL(".", import.meta.url).pathname;

// dontAsk denies everything outside the allowlist, but a skill's allowed-tools still grants its own tools,
// so writes are denied explicitly. log_past_time is denied because the timesheet skill grants it
// and the real clockify-mcp is connected. A test may override allowed/disallowed via config.
const defaultAllowed =
  "Read Grep Glob Skill Bash(pnpm *) Bash(jq *) Bash(sort *) Bash(uniq *) Bash(awk *) Bash(wc *) Bash(date *) Bash(git status*) Bash(git diff*) Bash(git -C * status*) Bash(git -C * diff*)";
const defaultDisallowed = "Write Edit NotebookEdit mcp__clockify-mcp__log_past_time";

export default class {
  constructor(options) {
    this.config = options.config ?? {};
    this.label = options.label;
  }

  id() {
    return this.label;
  }

  async callApi(prompt, context) {
    // settings merges over the user's settings, e.g. { outputStyle: "default" } for an arm without the adhd style.
    // stripSkill drops the Skill tool so a denied skill call cannot leave a self-report tail in measured output.
    // scratch runs in a throwaway copy of the fixture, so Edit can change files without touching the shared fixture.
    const { model, effort, agent, env, allowed = defaultAllowed, disallowed = defaultDisallowed, settings, stripSkill, scratch } = this.config;
    const allowedTools = stripSkill ? allowed.split(" ").filter((t) => t !== "Skill").join(" ") : allowed;
    const flags = [
      ...(model ? ["--model", model] : []),
      ...(effort ? ["--effort", effort] : []),
      ...(agent ? ["--agent", agent] : []),
      ...(settings ? ["--settings", JSON.stringify(settings)] : []),
    ];
    const fixture = `${here}fixtures/${context.vars.fixture ?? "default"}`;
    const cwd = scratch ? await scratchCopy(fixture) : fixture;
    const { stdout } = await run(
      "claude",
      [
        "-p", prompt,
        "--no-session-persistence",
        "--permission-mode", "dontAsk",
        "--add-dir", `${homedir()}/.claude/logs`,
        "--allowedTools", allowedTools,
        "--disallowedTools", disallowed,
        "--output-format", "stream-json",
        "--verbose",
        ...flags,
      ],
      {
        cwd,
        env: { ...process.env, ...env },
        maxBuffer: 64 * 1024 * 1024,
      },
    ).finally(() => scratch && rm(cwd, { recursive: true, force: true }));
    return fromStream(stdout);
  }
}

async function scratchCopy(fixture) {
  const dir = await mkdtemp(join(tmpdir(), "eval-"));
  await cp(fixture, dir, { recursive: true, filter: (src) => !src.includes("/node_modules") });
  await symlink(join(fixture, "node_modules"), join(dir, "node_modules"));
  return dir;
}

function fromStream(stdout) {
  const events = stdout.split("\n").filter((line) => line.trim()).map((line) => JSON.parse(line));
  const names = new Map();
  const tools = [];
  for (const event of events) {
    for (const block of event.message?.content ?? []) {
      if (block.type === "tool_use") names.set(block.id, block.name);
      if (block.type === "tool_result") {
        const text = typeof block.content === "string" ? block.content : JSON.stringify(block.content);
        tools.push({ name: names.get(block.tool_use_id), isError: block.is_error === true, text: text.slice(0, 300) });
      }
    }
  }
  const result = events.findLast((event) => event.type === "result");
  if (!result) throw new Error(`claude -p ended without a result event:\n${stdout.slice(-2000)}`);
  return { output: result.result, metadata: { tools } };
}
