import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";
import { parityExpectation } from "./parity.mjs";

const fixture = new URL("./fixtures/", import.meta.url);

test("the parity fixture matches what the TypeScript implementation produces", async () => {
  // ios/PracticeKit is tested against parity-expected.json. If this fails, the
  // parser or the period formulas changed: regenerate the file with
  // `pnpm parity:write`, then make the Swift port agree.
  const text = await readFile(new URL("parity-sheet.gviz.txt", fixture), "utf8");
  const expected = JSON.parse(await readFile(new URL("parity-expected.json", fixture), "utf8"));
  assert.deepEqual(parityExpectation(text), expected);
});
