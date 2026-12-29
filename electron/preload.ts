import { contextBridge, ipcRenderer } from "electron";
import type { PracticeAPI, UpdateStatus } from "../app/electron-api";

const practiceAPI: PracticeAPI = {
  getSetupStatus: () => ipcRenderer.invoke("practice:get-setup-status"),
  configurePracticeLog: (sheetUrl, userName) => (
    ipcRenderer.invoke("practice:configure", sheetUrl, userName)
  ),
  getPracticeData: () => ipcRenderer.invoke("practice:get-data"),
  openSharingHelp: () => ipcRenderer.invoke("practice:open-sharing-help"),
  openPracticeLog: () => ipcRenderer.invoke("practice:open-sheet"),
  getUpdateStatus: () => ipcRenderer.invoke("updates:get-status"),
  onUpdateStatus: listener => {
    const handler = (_event: Electron.IpcRendererEvent, status: UpdateStatus) => listener(status);
    ipcRenderer.on("updates:status", handler);
    return () => {
      ipcRenderer.removeListener("updates:status", handler);
    };
  },
  installUpdate: () => ipcRenderer.invoke("updates:install"),
};

contextBridge.exposeInMainWorld("practiceAPI", practiceAPI);
