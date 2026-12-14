import { app, type BrowserWindow } from "electron";
import { PRACTICE_PERIOD_DAYS } from "../app/practice-data";

// Launch test for the packaged app, run by scripts/smoke-test.mjs and the
// Package workflow. It catches what builds cleanly but breaks at runtime: an
// Electron, React or Vite update that crashes on launch, breaks the preload
// bridge, or renders a blank window.
//
// `--smoke-test=<dir>` points userData at a folder the script has filled with
// settings and a cached Practice Log. The run is offline, so the dashboard
// opens from that cache through the same fallback a user without a network
// connection gets, and the test never depends on Google.

const SMOKE_TEST_FLAG = "--smoke-test=";
const TIMEOUT_MS = 30_000;

/** The settings folder passed with --smoke-test=<dir>, or null when not testing. */
export const smokeTestDirectory = (() => {
  const argument = process.argv.find(value => value.startsWith(SMOKE_TEST_FLAG));
  return argument?.slice(SMOKE_TEST_FLAG.length) || null;
})();

/** Must run before the app is ready, like the dev userData redirect. */
export function prepareSmokeTest() {
  if (!smokeTestDirectory) return;
  app.setPath("userData", smokeTestDirectory);
  globalThis.fetch = () => Promise.reject(new Error("The smoke test runs offline"));
}

function finish(passed: boolean, message: string) {
  if (passed) console.log(`Smoke test passed: ${message}`);
  else console.error(`Smoke test failed: ${message}`);
  app.exit(passed ? 0 : 1);
}

export function runSmokeTest(window: BrowserWindow) {
  const consoleErrors: string[] = [];
  const timeout = setTimeout(
    () => finish(false, `the dashboard did not render within ${TIMEOUT_MS / 1_000} seconds`),
    TIMEOUT_MS,
  );

  window.webContents.on("console-message", details => {
    if (details.level === "error") consoleErrors.push(details.message);
  });

  window.webContents.on("render-process-gone", (_event, details) => {
    clearTimeout(timeout);
    finish(false, `the renderer exited (${details.reason})`);
  });

  window.webContents.on("did-fail-load", (_event, code, description, _url, isMainFrame) => {
    if (!isMainFrame) return;
    clearTimeout(timeout);
    finish(false, `the renderer could not load: ${code} ${description}`);
  });

  window.webContents.once("did-finish-load", async () => {
    try {
      const result = await window.webContents.executeJavaScript(`
        (async () => {
          if (!window.practiceAPI) throw new Error("the preload API is missing");
          const deadline = Date.now() + 15000;
          while (Date.now() < deadline) {
            const days = document.querySelectorAll(".activity-card button.cell:not(:disabled)").length;
            // The strong holds a compact copy for the eye and a spelled-out one
            // for screen readers; report the compact one alone.
            const strong = document.querySelector(".projection-result strong");
            const average = (strong?.querySelector('[aria-hidden="true"]') ?? strong)?.textContent?.trim();
            if (days && average) {
              return {
                days,
                average,
                total: document.body.textContent.includes("Total practice time"),
              };
            }
            await new Promise(resolve => setTimeout(resolve, 100));
          }
          throw new Error("the dashboard never rendered its heatmap and projection");
        })()
      `);
      clearTimeout(timeout);

      if (result.days !== PRACTICE_PERIOD_DAYS) {
        finish(false, `the heatmap has ${result.days} days, expected ${PRACTICE_PERIOD_DAYS}`);
      } else if (!result.total) {
        finish(false, "the practice summary did not render");
      } else if (consoleErrors.length) {
        finish(false, `the renderer logged errors:\n${consoleErrors.join("\n")}`);
      } else {
        finish(true, `dashboard rendered ${result.days} days; projected average ${result.average}`);
      }
    } catch (error) {
      clearTimeout(timeout);
      finish(false, error instanceof Error ? error.message : String(error));
    }
  });
}
