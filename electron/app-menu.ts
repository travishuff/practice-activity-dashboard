import { app, Menu, type MenuItemConstructorOptions } from "electron";

/** Electron's default macOS menu, plus the update commands in the app menu. */
export function installAppMenu(updates: {
  automaticChecks: boolean;
  checkForUpdates: () => void;
  setAutomaticChecks: (enabled: boolean) => void;
}) {
  const updateItems: MenuItemConstructorOptions[] = [
    { label: "Check for Updates…", click: () => updates.checkForUpdates() },
    {
      label: "Check for Updates Automatically",
      type: "checkbox",
      checked: updates.automaticChecks,
      click: item => updates.setAutomaticChecks(item.checked),
    },
  ];

  const template: MenuItemConstructorOptions[] = [
    {
      label: app.name,
      submenu: [
        { role: "about" },
        { type: "separator" },
        ...updateItems,
        { type: "separator" },
        { role: "services" },
        { type: "separator" },
        { role: "hide" },
        { role: "hideOthers" },
        { role: "unhide" },
        { type: "separator" },
        { role: "quit" },
      ],
    },
    { role: "fileMenu" },
    { role: "editMenu" },
    { role: "viewMenu" },
    { role: "windowMenu" },
  ];

  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}
