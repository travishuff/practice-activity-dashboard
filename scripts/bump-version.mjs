// Bumps the release version everywhere it is spelled out.
//
//   node scripts/bump-version.mjs <major|minor|patch>
//
// Prints the new version on stdout. Run by .github/workflows/release-label.yml
// when a pull request carrying a release label is merged.
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import process from "node:process";
import { fileURLToPath, pathToFileURL } from "node:url";

export const RELEASE_LEVELS = ["major", "minor", "patch"];

export function nextVersion(version, level) {
  const match = /^(\d+)\.(\d+)\.(\d+)$/.exec(version);
  if (!match) {
    throw new Error(`Cannot bump ${JSON.stringify(version)}: expected MAJOR.MINOR.PATCH`);
  }
  const [major, minor, patch] = match.slice(1).map(Number);
  switch (level) {
    case "major":
      return `${major + 1}.0.0`;
    case "minor":
      return `${major}.${minor + 1}.0`;
    case "patch":
      return `${major}.${minor}.${patch + 1}`;
    default:
      throw new Error(`Unknown release level ${JSON.stringify(level)}`);
  }
}

// Each file that spells the version, and how to rewrite it. A rewrite that
// finds nothing to change throws, so a reworded file cannot silently keep
// shipping the old version.
const FILES = {
  "package.json": (text, from, to) =>
    replaceRequired(text, `"version": "${from}"`, `"version": "${to}"`),
  "app/version.ts": (text, from, to) =>
    replaceRequired(text, `APP_VERSION = "${from}"`, `APP_VERSION = "${to}"`),
  // Download links and the tag example all use the v-prefixed form.
  "README.md": (text, from, to) => replaceRequired(text, `v${from}`, `v${to}`),
};

export function rewriteFile(name, text, from, to) {
  return FILES[name](text, from, to);
}

function replaceRequired(text, search, replacement) {
  if (!text.includes(search)) {
    throw new Error(`Expected to find ${JSON.stringify(search)}`);
  }
  return text.replaceAll(search, replacement);
}

async function main() {
  const level = process.argv[2];
  if (!RELEASE_LEVELS.includes(level)) {
    throw new Error(`Usage: bump-version.mjs <${RELEASE_LEVELS.join("|")}>`);
  }
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
  const { version: from } = JSON.parse(
    await readFile(path.join(root, "package.json"), "utf8"),
  );
  const to = nextVersion(from, level);

  // Read and rewrite everything before writing anything, so a failure leaves
  // the tree untouched.
  const updates = await Promise.all(
    Object.keys(FILES).map(async (name) => {
      const file = path.join(root, name);
      return [file, rewriteFile(name, await readFile(file, "utf8"), from, to)];
    }),
  );
  await Promise.all(updates.map(([file, text]) => writeFile(file, text)));
  process.stdout.write(`${to}\n`);
}

// argv[1] is absent under `node -e` or a REPL, where this is only imported.
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main();
}
