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
  providers: [...providers, { id: "file://claude.mjs", label: "qa", config: { agent: "qa" } }],
  defaultTest: {
    options: { provider: "file://pi-judge.mjs" },
    assert: [
      { type: "not-contains", value: "—" },
      { type: "javascript", value: "!/goede vraag|goed idee|mooi plan|great question/i.test(output)" },
    ],
  },
  tests: "file://tests.yaml",
};
