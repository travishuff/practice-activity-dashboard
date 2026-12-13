// Pure helpers for the auto-updater. Imports nothing from `electron`, so it can
// be unit tested in plain Node; electron/updater.ts holds the Electron side.

/**
 * update.electronjs.org serves updates for public GitHub repositories from
 * their GitHub Releases. It picks the macOS asset by a `-darwin-universal.zip`
 * name and the Windows one from the release's Squirrel RELEASES file, which is
 * why scripts/build-release.mjs names and uploads them the way it does.
 */
export const UPDATE_SERVER = "https://update.electronjs.org";
export const UPDATE_REPOSITORY = "travishuff/practice-activity-dashboard";

/**
 * The first check waits this long after launch. Squirrel.Windows holds a lock
 * on the app for a few seconds after an install, and checks fail until it
 * lets go.
 */
export const UPDATE_CHECK_DELAY_MS = 10_000;
export const UPDATE_CHECK_INTERVAL_MS = 24 * 60 * 60 * 1_000;

/** Dev-only flag that pretends an update was downloaded, to show the button. */
export const DEV_UPDATE_FLAG = "--update-available=";

/**
 * The feed for this platform, or null where there are no updates.
 *
 * macOS ships one universal build, so every Mac asks for it by name rather
 * than relying on the server's fallback from `darwin-arm64`. Windows ships
 * x64 only, which is also what an x64 build reports on an ARM PC.
 */
export function updateFeedUrl(platform: string, arch: string, version: string) {
  if (platform === "darwin") {
    return `${UPDATE_SERVER}/${UPDATE_REPOSITORY}/darwin-universal/${version}`;
  }
  if (platform === "win32" && arch === "x64") {
    return `${UPDATE_SERVER}/${UPDATE_REPOSITORY}/win32-x64/${version}`;
  }
  return null;
}

/** "v1.3.0" or "1.3.0" → "1.3.0"; anything else → null. */
export function releaseVersion(releaseName: unknown) {
  if (typeof releaseName !== "string") return null;
  const match = /^v?(\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?)$/.exec(releaseName.trim());
  return match ? match[1] : null;
}

/** The version passed as `--update-available=1.9.9`, or null. */
export function devUpdateVersion(argv: readonly string[]) {
  const flag = argv.find(argument => argument.startsWith(DEV_UPDATE_FLAG));
  return flag ? releaseVersion(flag.slice(DEV_UPDATE_FLAG.length)) : null;
}

/**
 * GitHub's generated release notes, as plain text for a native dialog.
 *
 * Drops the headings and the "Full Changelog" link, and the "by @user in
 * <pull request URL>" credit on each line, which only make sense on GitHub.
 */
export function releaseNotesText(notes: unknown, maxLength = 600) {
  if (typeof notes !== "string") return "";
  const lines = notes
    .replace(/<[^>]+>/g, "")
    .split(/\r?\n/)
    .map(line => line.trim())
    .filter(line => line && !/^#+\s/.test(line) && !/^\*\*Full Changelog\*\*/.test(line))
    .map(line => line
      .replace(/^[*-]\s+/, "• ")
      .replace(/\s+by @\S+ in https?:\/\/\S+$/, "")
      .replace(/\*\*(.+?)\*\*/g, "$1"));
  const text = lines.join("\n");
  return text.length > maxLength ? `${text.slice(0, maxLength - 1).trimEnd()}…` : text;
}
