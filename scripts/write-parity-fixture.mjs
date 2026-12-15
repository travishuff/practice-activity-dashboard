// Regenerates tests/fixtures/parity-expected.json from the TypeScript
// implementation. The Swift port in ios/PracticeKit is tested against the same
// file, which is what keeps the two parsers and period formulas in step.
//
//   pnpm parity:write
import { readFile, writeFile } from "node:fs/promises";
import { parityExpectation } from "../tests/parity.mjs";

const fixture = new URL("../tests/fixtures/", import.meta.url);
const text = await readFile(new URL("parity-sheet.gviz.txt", fixture), "utf8");
await writeFile(
  new URL("parity-expected.json", fixture),
  `${JSON.stringify(parityExpectation(text), null, 2)}\n`,
);
