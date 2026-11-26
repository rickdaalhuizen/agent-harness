// Post-run readability reporter. Usage: node metrics/readability.mjs <run.json> [<run.json> ...]
// Prints Flesch Reading Ease (higher = easier) and structure stats per provider group.
// Report-only: measured Flesch RE does not separate the adhd A/B (style on 60-64 vs off 63-66),
// so this tracks compactness drift between runs; the scoring discriminator stays the LLM rubric.
// promptfoo 0.124.1 has no top-level custom-metrics config key, hence post-run.
import fs from "node:fs";

function syllables(word) {
  const w = word.toLowerCase().replace(/[^a-z]/g, "");
  if (w.length <= 3) return 1;
  const m = w.replace(/e$/, "").match(/[aeiouy]+/g);
  return Math.max(1, m ? m.length : 1);
}
const wordsOf = (t) => t.replace(/[#*`>_|[\]()-]+/g, " ").replace(/\s+/g, " ").split(/\s+/).filter((w) => /[a-z]/i.test(w));
const sentencesOf = (t) =>
  t.split(/[.!?]+(?=\s|$)/)
    .map((s) => wordsOf(s))
    .filter((ws) => ws.length >= 3);

function stats(texts) {
  let W = 0, S = 0, SYL = 0, lines = 0, listLines = 0, chars = 0;
  for (const t of texts) {
    const ws = wordsOf(t), ss = sentencesOf(t);
    W += ws.length;
    S += ss.length;
    SYL += ws.reduce((a, w) => a + syllables(w), 0);
    chars += t.length;
    const ls = t.split("\n").filter((l) => l.trim());
    lines += ls.length;
    listLines += ls.filter((l) => /^\s*(\d+[.)]|[-*])\s/.test(l)).length;
  }
  const ASL = W / Math.max(1, S), ASW = SYL / Math.max(1, W);
  return {
    n: texts.length,
    words: W,
    flesch: Math.round((206.835 - 1.015 * ASL - 84.6 * ASW) * 10) / 10,
    avgSentence: ASL.toFixed(1),
    listPct: Math.round((100 * listLines) / Math.max(1, lines)),
    avgCharsPerLine: Math.round(chars / Math.max(1, lines)),
  };
}

for (const file of process.argv.slice(2)) {
  const j = JSON.parse(fs.readFileSync(file, "utf8"));
  const byProvider = new Map();
  for (const r of j.results?.results ?? []) {
    const out = r.response?.output ?? r.output ?? "";
    if (!out) continue;
    const label = r.provider?.label ?? r.provider?.id ?? "?";
    if (!byProvider.has(label)) byProvider.set(label, []);
    byProvider.get(label).push(out);
  }
  console.log(`\n${file}`);
  for (const [label, texts] of byProvider) {
    const s = stats(texts);
    console.log(
      `  ${label}: n=${s.n} FleschRE=${s.flesch} avgSentence=${s.avgSentence}w listLines=${s.listPct}% avgLine=${s.avgCharsPerLine}ch`
    );
  }
  const all = [...byProvider.values()].flat();
  const s = stats(all);
  console.log(`  ALL: n=${s.n} FleschRE=${s.flesch} avgSentence=${s.avgSentence}w listLines=${s.listPct}% avgLine=${s.avgCharsPerLine}ch`);
}
