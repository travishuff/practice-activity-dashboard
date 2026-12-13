import assert from "node:assert/strict";
import test from "node:test";
import {
  devUpdateVersion,
  releaseNotesText,
  releaseVersion,
  updateFeedUrl,
} from "../electron/update-feed.ts";

test("every Mac asks for the universal build", () => {
  const expected = "https://update.electronjs.org/travishuff/practice-activity-dashboard/darwin-universal/1.2.0";
  assert.equal(updateFeedUrl("darwin", "arm64", "1.2.0"), expected);
  assert.equal(updateFeedUrl("darwin", "x64", "1.2.0"), expected);
});

test("Windows updates only the x64 build it ships", () => {
  assert.equal(
    updateFeedUrl("win32", "x64", "1.2.0"),
    "https://update.electronjs.org/travishuff/practice-activity-dashboard/win32-x64/1.2.0",
  );
  assert.equal(updateFeedUrl("win32", "arm64", "1.2.0"), null);
  assert.equal(updateFeedUrl("linux", "x64", "1.2.0"), null);
});

test("release names become bare versions", () => {
  assert.equal(releaseVersion("v1.3.0"), "1.3.0");
  assert.equal(releaseVersion("1.3.0"), "1.3.0");
  assert.equal(releaseVersion(" v2.0.0-beta.1 "), "2.0.0-beta.1");
  assert.equal(releaseVersion("Practice Activity 1.3"), null);
  assert.equal(releaseVersion(undefined), null);
});

test("the dev flag fakes an update only with a valid version", () => {
  assert.equal(devUpdateVersion(["electron", ".", "--update-available=9.9.9"]), "9.9.9");
  assert.equal(devUpdateVersion(["electron", ".", "--update-available=soon"]), null);
  assert.equal(devUpdateVersion(["electron", "."]), null);
});

test("generated release notes read as plain text", () => {
  const notes = [
    "## What's Changed",
    "* Add a projected daily average card by @someone in https://github.com/o/r/pull/27",
    "* Cut releases from a pull request label by @someone in https://github.com/o/r/pull/28",
    "",
    "**Full Changelog**: https://github.com/o/r/compare/v1.1.1...v1.2.0",
  ].join("\n");
  assert.equal(
    releaseNotesText(notes),
    "• Add a projected daily average card\n• Cut releases from a pull request label",
  );
  assert.equal(releaseNotesText(undefined), "");
  assert.equal(releaseNotesText("x".repeat(50), 10), `${"x".repeat(9)}…`);
});
