// Copyright © 2026 Devin B. Royal. All Rights Reserved.
const {app, BrowserWindow} = require("electron");

const dashboardUrl = process.env.ROYAL_DASHBOARD_URL || "http://localhost:5173";

function createWindow() {
  const win = new BrowserWindow({
    width: 1280,
    height: 860,
    webPreferences: {contextIsolation: true, nodeIntegration: false}
  });
  win.loadURL(dashboardUrl);
}

app.whenReady().then(createWindow);
app.on("window-all-closed", () => {
  if (process.platform !== "darwin") app.quit();
});
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
