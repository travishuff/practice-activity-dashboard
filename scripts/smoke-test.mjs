// Launches a packaged Practice Activity with sample data and checks that the
// dashboard renders. See electron/smoke-test.ts for what the app checks.
//
//   node scripts/smoke-test.mjs "<path to Practice Activity.app>"
//
// Exits with the app's exit code: 0 when the dashboard rendered.
import { spawn } from "node:child_process";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import process from "node:process";

const SHEET_URL = "https://docs.google.com/spreadsheets/d/smoke-test/edit";
const LOGGED_DAYS = 100;
const TIMEOUT_MS = 60_000;

const appPath = process.argv[2];
if (!appPath) {
  throw new Error('Usage: smoke-test.mjs "<path to Practice Activity.app>"');
}
const executable = appPath.endsWith(".app")
  ? path.join(appPath, "Contents", "MacOS", "Practice Activity")
  : appPath;

function localDateKey(date) {
  const pad = value => String(value).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

// A period that started LOGGED_DAYS ago and has a row for every day so far,
// including today, with a rest day each week.
function samplePayload() {
  const today = new Date();
  const data = Array.from({ length: LOGGED_DAYS }, (_, index) => {
    const date = new Date(today);
    date.setDate(today.getDate() - (LOGGED_DAYS - 1 - index));
    const minutes = index % 7 === 6 ? 0 : 30 + ((index * 37) % 120);
    return { date: localDateKey(date), minutes, items: minutes ? ["Rudiments"] : [] };
  });
  return {
    data,
    periodStart: data[0].date,
    totalHours: data.reduce((sum, day) => sum + day.minutes, 0) / 60,
    live: true,
    checkedAt: new Date().toISOString(),
    error: null,
    warnings: [],
  };
}

const userData = await mkdtemp(path.join(tmpdir(), "practice-activity-smoke-"));
try {
  await writeFile(
    path.join(userData, "settings.json"),
    JSON.stringify({ sheetUrl: SHEET_URL, userName: "Smoke Test" }),
  );
  await writeFile(
    path.join(userData, "practice-cache.json"),
    JSON.stringify({ sheetUrl: SHEET_URL, payload: samplePayload() }),
  );

  const code = await new Promise((resolve, reject) => {
    const child = spawn(executable, [`--smoke-test=${userData}`], { stdio: "inherit" });
    const timer = setTimeout(() => {
      console.error(`Smoke test failed: the app was still running after ${TIMEOUT_MS / 1_000} seconds`);
      child.kill("SIGKILL");
    }, TIMEOUT_MS);
    child.on("error", reject);
    child.on("exit", (exitCode, signal) => {
      clearTimeout(timer);
      resolve(exitCode ?? (signal ? 1 : 0));
    });
  });
  process.exitCode = code;
} finally {
  await rm(userData, { recursive: true, force: true });
}
