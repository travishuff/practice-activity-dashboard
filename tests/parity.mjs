import { parseGvizRows, parsePracticeDays } from "../app/practice-sheet.ts";
import { summarizePracticePeriod } from "../app/practice-metrics.ts";

/** "Today" for the parity fixture, ten days into the period. */
export const PARITY_TODAY = "2026-01-10";

/**
 * What the TypeScript implementation makes of the parity fixture. The Swift
 * tests in ios/PracticeKit assert the same numbers.
 */
export function parityExpectation(text) {
  const parsed = parsePracticeDays(parseGvizRows(text));
  const summary = summarizePracticePeriod(parsed.data, {
    periodStart: parsed.periodStart,
    today: PARITY_TODAY,
  });
  return {
    today: PARITY_TODAY,
    parsed,
    summary: {
      periodStart: summary.periodStart,
      elapsedDays: summary.elapsedDays,
      practiceDays: summary.practiceDays,
      daysOff: summary.daysOff,
      remainingDays: summary.remainingDays,
      daily: summary.daily,
      streaks: summary.streaks,
      elapsedMinutes: summary.days.filter(day => day.elapsed).map(day => day.minutes),
    },
  };
}
