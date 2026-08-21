"use strict";
const assert = require("node:assert/strict");
const path = require("node:path");
const addonPath = process.env.BAML_ADDON_PATH
  ? path.resolve(process.env.BAML_ADDON_PATH)
  : path.join(__dirname, `baml-0.225.0.${process.platform}-${process.arch}.node`);
const { Baml225Parser } = require(addonPath);
const contract = `
enum ScoutStatus {
  FOUND
  NOT_FOUND
}
class ScoutResult {
  status ScoutStatus
  candidates string[]
  rationale string
}
function Scout() -> ScoutResult {
  client "openai/gpt-4o-mini"
  prompt #"{{ ctx.output_format }}"#
}`;
const raw = `I checked the likely files.\n\n\`\`\`json\n{\n  "status": "FOUND",\n  "candidates": ["alpha", "beta",],\n  "rationale": "matched two likely targets",\n}\n\`\`\`\nHope that helps.`;
const parser = new Baml225Parser();
const schema = parser.outputFormat(contract, "Scout");
const extracted = parser.parseRaw(raw);
const parsed = parser.parseFunction(contract, "Scout", raw);
assert.deepEqual(parsed, { status: "FOUND", candidates: ["alpha", "beta"], rationale: "matched two likely targets" });
console.log("UPSTREAM_COMMIT=da2a673b52dceea8bc592462ab3b0ba2d965f65e");
console.log("MODE=exact BAML SAP (JSONish + schema-aligned coercion)");
console.log("OUTPUT_FORMAT:\n" + schema);
console.log("RAW_JSONISH=" + JSON.stringify(extracted));
console.log("TYPED=" + JSON.stringify(parsed));
