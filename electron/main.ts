import { app, BrowserWindow, ipcMain, shell } from "electron";
import path from "node:path";
import { MAX_USER_NAME_LENGTH, normalizeUserName } from "../app/user-name";
import { installAppMenu } from "./app-menu";
import { prepareSmokeTest, runSmokeTest, smokeTestDirectory } from "./smoke-test";
import {
  devSheetUrl,
  isDevEnvironment,
  applyDevUserDataDirectory,
} from "./dev-environment";
import {
  configurePracticeLog,
  getPracticeData,
  getSetupStatus,
  practiceLogViewUrl,
} from "./practice-service";
import {
  automaticChecksEnabled,
  checkForUpdatesNow,
  getUpdateStatus,
  installUpdate,
  setAutomaticChecks,
  startUpdater,
} from "./updater";

const SHARING_HELP_URL = "https://support.google.com/drive/answer/2494822";
let mainWindow: BrowserWindow | null = null;

// Before anything resolves userData, so dev never touches the installed app's
// settings or cache.
applyDevUserDataDirectory();
prepareSmokeTest();

function announceDevEnvironment() {
  if (!isDevEnvironment()) return;
  const sheetUrl = devSheetUrl();
  console.log(`[dev] settings directory: ${app.getPath("userData")}`);
  console.log(
    sheetUrl
      ? `[dev] Practice Log override: ${sheetUrl}`
      : "[dev] no Practice Log override; using saved dev settings",
  );
}

function requireTrustedSender(event: Electron.IpcMainInvokeEvent) {
  if (!mainWindow || event.sender !== mainWindow.webContents) {
    throw new Error("Rejected IPC call from an untrusted renderer");
  }
}

function registerIpcHandlers() {
  ipcMain.handle("practice:get-setup-status", event => {
    requireTrustedSender(event);
    return getSetupStatus();
  });

  ipcMain.handle("practice:configure", (event, sheetUrl: unknown, userName: unknown) => {
    requireTrustedSender(event);
    if (typeof sheetUrl !== "string" || sheetUrl.length > 2_048) {
      return {
        ok: false,
        error: {
          code: "invalid_source",
          message: "Enter a valid Google Sheets sharing URL",
        },
      };
    }

    if (userName !== undefined && typeof userName !== "string") {
      return {
        ok: false,
        error: {
          code: "invalid_name",
          message: "Enter a valid name or leave the name field blank",
        },
      };
    }

    const normalizedUserName = typeof userName === "string"
      ? normalizeUserName(userName)
      : null;
    if (normalizedUserName && normalizedUserName.length > MAX_USER_NAME_LENGTH) {
      return {
        ok: false,
        error: {
          code: "invalid_name",
          message: `Name must be ${MAX_USER_NAME_LENGTH} characters or fewer`,
        },
      };
    }

    return configurePracticeLog(sheetUrl, normalizedUserName);
  });

  ipcMain.handle("practice:get-data", event => {
    requireTrustedSender(event);
    return getPracticeData();
  });

  ipcMain.handle("practice:open-sharing-help", async event => {
    requireTrustedSender(event);
    await shell.openExternal(SHARING_HELP_URL);
  });

  // The renderer names no URL: main opens the saved Practice Log, so a
  // compromised page cannot use this to open anything else.
  ipcMain.handle("practice:open-sheet", async event => {
    requireTrustedSender(event);
    const url = await practiceLogViewUrl();
    if (url) await shell.openExternal(url);
  });

  ipcMain.handle("updates:get-status", event => {
    requireTrustedSender(event);
    return getUpdateStatus();
  });

  ipcMain.handle("updates:install", async event => {
    requireTrustedSender(event);
    await installUpdate();
  });
}

async function setUpUpdates() {
  // A smoke-test run is a throwaway launch of a build that must not update.
  if (smokeTestDirectory) return;
  await startUpdater({ getWindow: () => mainWindow });
  installAppMenu({
    automaticChecks: automaticChecksEnabled(),
    checkForUpdates: () => void checkForUpdatesNow(),
    setAutomaticChecks: enabled => void setAutomaticChecks(enabled),
  });
}

function createWindow() {
  mainWindow = new BrowserWindow({
    show: !smokeTestDirectory,
    width: 1_280,
    height: 900,
    minWidth: 840,
    minHeight: 640,
    backgroundColor: "#f4f6f2",
    title: "Practice Activity",
    webPreferences: {
      preload: path.join(__dirname, "preload.cjs"),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true,
    },
  });

  mainWindow.webContents.setWindowOpenHandler(() => ({ action: "deny" }));
  mainWindow.webContents.on("will-navigate", event => event.preventDefault());
  if (smokeTestDirectory) runSmokeTest(mainWindow);

  if (MAIN_WINDOW_VITE_DEV_SERVER_URL) {
    void mainWindow.loadURL(MAIN_WINDOW_VITE_DEV_SERVER_URL);
  } else {
    void mainWindow.loadFile(
      path.join(__dirname, `../renderer/${MAIN_WINDOW_VITE_NAME}/index.html`),
    );
  }

  mainWindow.on("closed", () => {
    mainWindow = null;
  });
}

app.whenReady().then(() => {
  announceDevEnvironment();
  registerIpcHandlers();
  createWindow();
  void setUpUpdates();

  app.on("activate", () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on("window-all-closed", () => {
  if (process.platform !== "darwin") app.quit();
});
