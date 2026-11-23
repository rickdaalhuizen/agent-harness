import { execFile } from "node:child_process";
import { promisify } from "node:util";

const run = promisify(execFile);

const flatten = (prompt) =>
  prompt.trimStart().startsWith("[")
    ? JSON.parse(prompt).map((m) => `${m.role}:\n${m.content}`).join("\n\n")
    : prompt;

export default class {
  constructor(options) {
    this.label = options.label ?? "pi-judge";
    this.config = options.config ?? {};
  }

  id() {
    return this.label;
  }

  async callApi(prompt) {
    const { model = "ninfer/qwen3.8-27b" } = this.config;
    const call = run(
      "pi",
      [
        "-p",
        "--no-session",
        "--no-tools",
        "--no-context-files",
        "--no-skills",
        "--no-extensions",
        "--no-mcp",
        "--model", model,
        `${flatten(prompt)}\n\nReply with the JSON object only.`,
      ],
      { maxBuffer: 16 * 1024 * 1024, timeout: 60_000 },
    );
    call.child.stdin.end();
    const { stdout } = await call;
    return { output: stdout.trim() };
  }
}
