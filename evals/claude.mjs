import { execFile } from "node:child_process";
import { homedir } from "node:os";
import { promisify } from "node:util";

const run = promisify(execFile);
const here = new URL(".", import.meta.url).pathname;

// dontAsk denies everything outside the allowlist, but a skill's allowed-tools still grants its own tools,
// so writes are denied explicitly. log_past_time is denied because the timesheet skill grants it
// and the real clockify-mcp is connected.
const allowed =
  "Read Grep Glob Skill Bash(pnpm *) Bash(jq *) Bash(sort *) Bash(uniq *) Bash(awk *) Bash(wc *) Bash(date *) Bash(git status*) Bash(git diff*) Bash(git -C * status*) Bash(git -C * diff*)";

export default class {
  constructor(options) {
    this.config = options.config ?? {};
    this.label = options.label;
  }

  id() {
    return this.label;
  }

  async callApi(prompt, context) {
    const { model, effort, agent, env } = this.config;
    const flags = [
      ...(model ? ["--model", model] : []),
      ...(effort ? ["--effort", effort] : []),
      ...(agent ? ["--agent", agent] : []),
    ];
    const { stdout } = await run(
      "claude",
      [
        "-p", prompt,
        "--no-session-persistence",
        "--permission-mode", "dontAsk",
        "--add-dir", `${homedir()}/.claude/logs`,
        "--allowedTools", allowed,
        "--disallowedTools", "Write Edit NotebookEdit mcp__clockify-mcp__log_past_time",
        ...flags,
      ],
      {
        cwd: `${here}fixtures/${context.vars.fixture ?? "default"}`,
        env: { ...process.env, ...env },
        maxBuffer: 64 * 1024 * 1024,
      },
    );
    return { output: stdout };
  }
}
