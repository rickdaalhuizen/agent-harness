import { execFile } from "node:child_process";
import { homedir } from "node:os";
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
    const { model, effort, agent, env, allowed = defaultAllowed, disallowed = defaultDisallowed, settings, stripSkill } = this.config;
    const allowedTools = stripSkill ? allowed.split(" ").filter((t) => t !== "Skill").join(" ") : allowed;
    const flags = [
      ...(model ? ["--model", model] : []),
      ...(effort ? ["--effort", effort] : []),
      ...(agent ? ["--agent", agent] : []),
      ...(settings ? ["--settings", JSON.stringify(settings)] : []),
    ];
    const { stdout } = await run(
      "claude",
      [
        "-p", prompt,
        "--no-session-persistence",
        "--permission-mode", "dontAsk",
        "--add-dir", `${homedir()}/.claude/logs`,
        "--allowedTools", allowedTools,
        "--disallowedTools", disallowed,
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
