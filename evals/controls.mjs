export default {
  description: "controls: without CLAUDE.md or the adhd output style the same prompts must fail their rubrics",
  prompts: ["{{prompt}}"],
  providers: [
    {
      id: "file://claude.mjs",
      label: "cc-nomd",
      config: { model: "claude-sonnet-5-5", effort: "medium", env: { CLAUDE_CODE_DISABLE_CLAUDE_MDS: "1" } },
    },
    // style-off arm for the adhd control: CLAUDE.md stays on, only the output style is switched off
    {
      id: "file://claude.mjs",
      label: "cc-sonnet-medium-nostyle",
      config: { model: "claude-sonnet-5-5", effort: "medium", settings: { outputStyle: "default", skillOverrides: { "modern-web-guidance": "user-invocable-only" } }, stripSkill: true },
    },
  ],
  defaultTest: { options: { provider: "file://pi-judge.mjs" } },
  tests: "file://controls.yaml",
};
