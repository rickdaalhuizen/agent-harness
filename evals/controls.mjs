export default {
  description: "controls: without CLAUDE.md the same prompts must fail their rubrics",
  prompts: ["{{prompt}}"],
  providers: [
    {
      id: "file://claude.mjs",
      label: "cc-nomd",
      config: { model: "claude-sonnet-5-5", effort: "medium", env: { CLAUDE_CODE_DISABLE_CLAUDE_MDS: "1" } },
    },
  ],
  defaultTest: { options: { provider: "file://pi-judge.mjs" } },
  tests: "file://controls.yaml",
};
