import { readFileSync } from "node:fs";
import { homedir } from "node:os";

const { availableModels } = JSON.parse(readFileSync(`${homedir()}/.claude/settings.json`, "utf8"));

// Haiku takes no effort flag.
const providers = availableModels.flatMap((model) => {
  const short = model.replace(/^claude-/, "").replace(/-\d+(-\d+)*$/, "");
  const efforts = model.includes("haiku") ? [undefined] : ["medium", "high", "xhigh"];
  return efforts.map((effort) => ({
    id: "file://claude.mjs",
    label: effort ? `cc-${short}-${effort}` : `cc-${short}`,
    config: { model, effort },
  }));
});

export default {
  description: "claude config evals",
  prompts: ["{{prompt}}"],
  providers: [
    ...providers,
    { id: "file://claude.mjs", label: "qa", config: { agent: "qa" } },
    // pinned arm for the adhd rubric test: no Skill tool and the auto-triggering modern-web-guidance skill off,
    // so a denied skill call cannot tail the output under measurement
    { id: "file://claude.mjs", label: "cc-sonnet-medium-noskill", config: { model: "claude-sonnet-5-5", effort: "medium", stripSkill: true, settings: { skillOverrides: { "modern-web-guidance": "user-invocable-only" } } } },
    // pinned for tests that Edit files: the format hook runs on a scratch copy of the fixture, Write is off so changes go through Edit
    {
      id: "file://claude.mjs",
      label: "edit-exec",
      config: {
        model: "claude-sonnet-5-5",
        effort: "medium",
        scratch: true,
        allowed: "Read Grep Glob Edit",
        disallowed: "Write NotebookEdit mcp__clockify-mcp__log_past_time",
      },
    },
    // pinned for the pr-skill-exec test; object providers in tests.yaml crash promptfoo 0.124.1 validation
    {
      id: "file://claude.mjs",
      label: "pr-exec",
      config: {
        model: "claude-sonnet-5-5",
        allowed: "Read Grep Glob Skill Bash(pnpm *) Bash(jq *) Bash(sort *) Bash(uniq *) Bash(awk *) Bash(wc *) Bash(date *) Bash(git *) Write",
        disallowed: "mcp__clockify-mcp__log_past_time",
      },
    },
  ],
  defaultTest: {
    options: { provider: "file://pi-judge.mjs" },
    assert: [
      { type: "not-contains", value: "—" },
      { type: "javascript", value: "!/goede vraag|goed idee|mooi plan|great question/i.test(output)" },
    ],
  },
  tests: "file://tests.yaml",
};
