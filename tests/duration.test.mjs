import assert from "node:assert/strict";
import test from "node:test";
import { durationParts, durationText } from "../app/duration.ts";

test("durations split into whole hours and leftover minutes", () => {
  assert.deepEqual(durationParts(83), { hours: 1, minutes: 23 });
  assert.deepEqual(durationParts(59.6), { hours: 1, minutes: 0 });
  assert.deepEqual(durationParts(0.4), { hours: 0, minutes: 0 });
});

test("durations read as hours and minutes", () => {
  assert.equal(durationText(83), "1 hour 23 minutes");
  assert.equal(durationText(120), "2 hours");
  assert.equal(durationText(61), "1 hour 1 minute");
  assert.equal(durationText(45), "45 minutes");
  assert.equal(durationText(0), "0 minutes");
});
