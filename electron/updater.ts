import {
  app,
  autoUpdater,
  type BrowserWindow,
  dialog,
  type MessageBoxOptions,
} from "electron";
import type { UpdateStatus } from "../app/electron-api";
import { isDevEnvironment } from "./dev-environment";
import { readUpdatePreferences, writeUpdatePreferences } from "./settings-store";
import {
  devUpdateVersion,
  releaseNotesText,
  releaseVersion,
  UPDATE_CHECK_DELAY_MS,
  UPDATE_CHECK_INTERVAL_MS,
  updateFeedUrl,
} from "./update-feed";

// Background checks never open a window. A downloaded update shows as a button
// in the dashboard's top bar; only a check started from the menu reports back
// with a dialog.

let getWindow: () => BrowserWindow | null = () => null;
let status: UpdateStatus = { ready: false };
let notes = "";
let feedConfigured = false;
let automaticChecks = true;
// True from the moment a check starts until it finds nothing, fails, or the
// update finishes downloading. Squirrel.Mac downloads again on every check
// that finds an update, so a second check must not start meanwhile.
let busy = false;
// True between update-available and update-downloaded (or a failed download).
let downloading = false;
let reportNextResult = false;
let timers: { first: NodeJS.Timeout; repeat: NodeJS.Timeout } | null = null;

const devVersion = isDevEnvironment() ? devUpdateVersion(process.argv) : null;

export function getUpdateStatus() {
  return status;
}

export function automaticChecksEnabled() {
  return automaticChecks;
}

function setStatus(next: UpdateStatus) {
  status = next;
  getWindow()?.webContents.send("updates:status", status);
}

function showDownloadingMessage() {
  return showMessage({
    type: "info",
    message: "A new version of Practice Activity is downloading",
    detail: "An Update button will appear at the top of the window when it is ready to install.",
  });
}

async function showMessage(options: MessageBoxOptions) {
  const window = getWindow();
  return window
    ? dialog.showMessageBox(window, options)
    : dialog.showMessageBox(options);
}

function check() {
  if (!feedConfigured || busy || status.ready) return;
  busy = true;
  autoUpdater.checkForUpdates();
}

function stopAutomaticChecks() {
  if (!timers) return;
  clearTimeout(timers.first);
  clearInterval(timers.repeat);
  timers = null;
}

function startAutomaticChecks() {
  stopAutomaticChecks();
  if (!feedConfigured || status.ready) return;
  timers = {
    first: setTimeout(check, UPDATE_CHECK_DELAY_MS),
    repeat: setInterval(check, UPDATE_CHECK_INTERVAL_MS),
  };
}

function listenForUpdates() {
  autoUpdater.on("update-available", () => {
    downloading = true;
    if (!reportNextResult) return;
    reportNextResult = false;
    void showDownloadingMessage();
  });

  autoUpdater.on("update-not-available", () => {
    busy = false;
    if (!reportNextResult) return;
    reportNextResult = false;
    void showMessage({
      type: "info",
      message: "Practice Activity is up to date",
      detail: `You have the latest version, ${app.getVersion()}.`,
    });
  });

  autoUpdater.on("error", error => {
    busy = false;
    downloading = false;
    console.error("Update check failed", error);
    if (!reportNextResult) return;
    reportNextResult = false;
    void showMessage({
      type: "warning",
      message: "Practice Activity could not check for updates",
      detail: error.message,
    });
  });

  autoUpdater.on("update-downloaded", (_event, releaseNotes, releaseName) => {
    busy = false;
    downloading = false;
    reportNextResult = false;
    stopAutomaticChecks();
    notes = releaseNotesText(releaseNotes);
    setStatus({ ready: true, version: releaseVersion(releaseName) });
  });
}

/**
 * Sets up updates for the installed app. Development builds never update;
 * `--update-available=<version>` makes them pretend one is ready instead.
 */
export async function startUpdater(options: {
  getWindow: () => BrowserWindow | null;
}) {
  getWindow = options.getWindow;
  automaticChecks = (await readUpdatePreferences()).automaticChecks;

  if (devVersion) {
    setStatus({ ready: true, version: devVersion });
    return;
  }

  const url = app.isPackaged
    ? updateFeedUrl(process.platform, app.getVersion())
    : null;
  if (!url) return;

  try {
    autoUpdater.setFeedURL({ url });
  } catch (error) {
    console.error("Updates are unavailable", error);
    return;
  }

  feedConfigured = true;
  listenForUpdates();
  if (automaticChecks) startAutomaticChecks();
}

export async function setAutomaticChecks(enabled: boolean) {
  automaticChecks = enabled;
  if (enabled) startAutomaticChecks();
  else stopAutomaticChecks();
  try {
    await writeUpdatePreferences({ automaticChecks: enabled });
  } catch (error) {
    // The choice still holds for this session; it just won't survive a restart.
    console.error("Could not save the automatic update preference", error);
  }
}

/** Check for Updates… in the menu: like a background check, but it answers. */
export async function checkForUpdatesNow() {
  if (status.ready) {
    await installUpdate();
    return;
  }
  if (!feedConfigured) {
    await showMessage({
      type: "info",
      message: "Updates are only available in the installed app",
      detail: isDevEnvironment()
        ? "Development builds never update themselves."
        : "This copy of Practice Activity cannot update itself.",
    });
    return;
  }
  // A background check already found an update and is fetching it, so there
  // is nothing new to check; say so now rather than when it finishes.
  if (downloading) {
    await showDownloadingMessage();
    return;
  }
  reportNextResult = true;
  check();
}

/** The Update button: show what's new and offer to restart into it. */
export async function installUpdate() {
  if (!status.ready) return;
  const name = status.version
    ? `Practice Activity ${status.version}`
    : "A new version of Practice Activity";

  if (devVersion) {
    await showMessage({
      type: "info",
      message: `${name} is ready to install`,
      detail: "This is a development build, which never updates itself. The button appears because of --update-available.",
    });
    return;
  }

  const { response } = await showMessage({
    type: "info",
    buttons: ["Restart Now", "Later"],
    defaultId: 0,
    cancelId: 1,
    message: `${name} is ready to install`,
    detail: [
      notes,
      "Practice Activity restarts to finish updating. If you choose Later, the update is installed the next time you open the app.",
    ].filter(Boolean).join("\n\n"),
  });
  if (response === 0) autoUpdater.quitAndInstall();
}
