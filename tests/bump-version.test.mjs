import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";
import packageJson from "../package.json" with { type: "json" };
import { nextVersion, rewriteFile } from "../scripts/bump-version.mjs";

test("each release level bumps its component and resets the ones below", () => {
  assert.equal(nextVersion("1.1.1", "major"), "2.0.0");
  assert.equal(nextVersion("1.1.1", "minor"), "1.2.0");
  assert.equal(nextVersion("1.1.1", "patch"), "1.1.2");
  assert.equal(nextVersion("1.9.9", "minor"), "1.10.0");
});

test("rejects versions and levels it cannot bump", () => {
  assert.throws(() => nextVersion("1.2.0-beta.1", "patch"), /MAJOR\.MINOR\.PATCH/);
  assert.throws(() => nextVersion("1.2", "patch"), /MAJOR\.MINOR\.PATCH/);
  assert.throws(() => nextVersion("1.2.0", "huge"), /Unknown release level/);
});

test("rewrites every file that spells the current version", async () => {
  const from = packageJson.version;
  const to = nextVersion(from, "minor");
  for (const name of ["package.json", "app/version.ts", "README.md"]) {
    const before = await readFile(new URL(`../${name}`, import.meta.url), "utf8");
    const after = rewriteFile(name, before, from, to);
    assert.ok(after.includes(to), `${name} does not have ${to}`);
    assert.ok(!after.includes(from), `${name} still has ${from}`);
  }
});

test("fails loudly when a file no longer spells the version", () => {
  assert.throws(
    () => rewriteFile("app/version.ts", 'export const APP_VERSION = "9.9.9";\n', "1.1.1", "1.2.0"),
    /Expected to find/,
  );
});
