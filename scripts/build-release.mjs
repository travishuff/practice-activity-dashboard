import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { copyFile, mkdir, readdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

const repositoryRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "..",
);
const packageJson = JSON.parse(
  await readFile(path.join(repositoryRoot, "package.json"), "utf8"),
);
const version = packageJson.version;
const target = process.argv[2];

if (!/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/.test(version)) {
  throw new Error(`package.json contains an invalid release version: ${version}`);
}

if (process.env.GITHUB_REF_NAME && process.env.GITHUB_REF_NAME !== `v${version}`) {
  throw new Error(
    `Git tag ${process.env.GITHUB_REF_NAME} does not match package.json version v${version}`,
  );
}

// `installer` is what people download. `updates` are the files Electron's
// auto-updater fetches through update.electronjs.org, which finds the macOS zip
// by its `-darwin-universal.zip` name and the Windows package through the
// RELEASES file. Squirrel's own files keep their names: RELEASES refers to the
// .nupkg by name.
const squirrelDirectory = path.join("out", "make", "squirrel.windows", "x64");
const targets = {
  mac: {
    buildScript: "make:mac",
    installer: {
      source: path.join("out", "make", "Practice Activity.dmg"),
      assetName: `Practice-Activity-v${version}-macOS-universal.dmg`,
    },
    updates: async () => [{
      source: path.join(
        "out",
        "make",
        "zip",
        "darwin",
        "universal",
        `Practice Activity-darwin-universal-${version}.zip`,
      ),
      assetName: `Practice-Activity-v${version}-darwin-universal.zip`,
    }],
  },
  win: {
    buildScript: "make:win",
    installer: {
      source: path.join(squirrelDirectory, "Practice Activity Setup.exe"),
      assetName: `Practice-Activity-v${version}-Windows-x64-Setup.exe`,
    },
    updates: async () => {
      const files = await readdir(path.join(repositoryRoot, squirrelDirectory));
      const packages = files.filter(name => name.endsWith(`-${version}-full.nupkg`));
      if (packages.length !== 1) {
        throw new Error(`Expected one ${version} full .nupkg, found ${packages.length}`);
      }
      return ["RELEASES", packages[0]].map(name => ({
        source: path.join(squirrelDirectory, name),
        assetName: name,
      }));
    },
  },
};

const releaseTarget = targets[target];
if (!releaseTarget) {
  throw new Error("Choose a release target: mac or win");
}

const buildCommand = process.platform === "win32"
  ? {
    command: "cmd.exe",
    args: ["/d", "/s", "/c", "pnpm.cmd", releaseTarget.buildScript],
  }
  : {
    command: "pnpm",
    args: [releaseTarget.buildScript],
  };
const build = spawnSync(
  buildCommand.command,
  buildCommand.args,
  { cwd: repositoryRoot, stdio: "inherit" },
);

if (build.error) throw build.error;
if (build.status !== 0) process.exit(build.status ?? 1);

const releaseDirectory = path.join(
  repositoryRoot,
  "out",
  "release",
  `v${version}`,
);
const assets = [releaseTarget.installer, ...await releaseTarget.updates()];
await mkdir(releaseDirectory, { recursive: true });

console.log(`\n${target} release artifacts for v${version}:`);
for (const asset of assets) {
  const destination = path.join(releaseDirectory, asset.assetName);
  await copyFile(path.join(repositoryRoot, asset.source), destination);
  console.log(destination);
}

// People verify the installer by hand; the update files carry their own
// integrity checks (code signature, RELEASES hashes).
const installerPath = path.join(releaseDirectory, releaseTarget.installer.assetName);
const digest = createHash("sha256")
  .update(await readFile(installerPath))
  .digest("hex");
const checksumFile = `${installerPath}.sha256`;
await writeFile(
  checksumFile,
  `${digest}  ${releaseTarget.installer.assetName}\n`,
  "utf8",
);
console.log(checksumFile);
