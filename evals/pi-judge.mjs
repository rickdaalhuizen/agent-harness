import { execFile } from "node:child_process";
import { promisify } from "node:util";

const run = promisify(execFile);

const flatten = (prompt) =>
  prompt.trimStart().startsWith("[")
    ? JSON.parse(prompt).map((m) => `${m.role}:\n${m.content}`).join("\n\n")
    : prompt;

const passed = (output) => /"pass"\s*:\s*true/i.test(output);

export default class {
  constructor(options) {
    this.label = options.label ?? "pi-judge";
    this.config = options.config ?? {};
  }

  id() {
    return this.label;
  }

  async judge(prompt) {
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
    return stdout.trim();
  }

  // Three independent passes, majority vote. Single-pass verdicts churn between runs
  // (arXiv 2610.30512), and one pass on one small judge sits below the reliability
  // mitigations measured in arXiv 2305.17926. The output stays one JSON object so
  // promptfoo's llm-rubric parser sees exactly the verdict.
  async callApi(prompt) {
    const [a, b, c] = await Promise.all([
      this.judge(prompt),
      this.judge(prompt),
      this.judge(prompt),
    ]);
    const votes = [a, b, c].map(passed);
    console.error(`[pi-judge] ${this.label} votes: ${votes.join(", ")}`);
    console.error(`[pi-judge] raw passes:\n${[a, b, c].join("\n---\n")}`);
    return {
      output: JSON.stringify({
        pass: votes.filter(Boolean).length >= 2,
        explanation: `majority of 3 judge passes: ${votes.join(", ")}`,
      }),
    };
  }
}
