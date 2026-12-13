import { useId, useState } from "react";
import {
  PROJECTION_MAX_DAYS,
  PROJECTION_MAX_HOURS,
  projectDailyAverage,
  type RollingPracticeSummary,
} from "./practice-metrics.ts";

const HOURS_STEP = 0.25;

function hoursText(hours: number) {
  return hours.toFixed(2);
}

function dayCount(days: number) {
  return `${days} ${days === 1 ? "day" : "days"}`;
}

function hourCount(hours: number) {
  return `${hours} ${hours === 1 ? "hour" : "hours"}`;
}

/**
 * "What if" calculator: how the daily average would move after more days of
 * practice at a given number of hours per day.
 */
export default function PracticeProjection({ summary }: { summary: RollingPracticeSummary }) {
  const id = useId();
  const daysId = `${id}-days`;
  const hoursId = `${id}-hours`;
  const titleId = `${id}-title`;
  const [days, setDays] = useState(0);
  const [hours, setHours] = useState(0);

  const projection = projectDailyAverage(summary, days, hours);
  // Compare at display precision so a sub-rounding change never reads "+0.00".
  const change = Number(hoursText(projection.projectedHours)) - Number(hoursText(projection.currentHours));
  const changeText = change === 0
    ? `No change from your current ${hoursText(projection.currentHours)}`
    : `${change > 0 ? "+" : "−"}${hoursText(Math.abs(change))} from your current ${hoursText(projection.currentHours)}`;

  return (
    <section className="projection" aria-labelledby={titleId}>
      <div className="projection-head">
        <h2 id={titleId}>Projected daily average</h2>
        <p>Add future practice to see how it changes your average hours per day.</p>
      </div>
      <div className="projection-body">
        <div className="projection-field">
          <label htmlFor={daysId}>Additional days</label>
          <input
            id={daysId}
            type="range"
            min={0}
            max={PROJECTION_MAX_DAYS}
            step={1}
            value={days}
            aria-valuetext={dayCount(days)}
            onChange={event => setDays(Number(event.target.value))}
          />
          <div className="projection-scale" aria-hidden="true">
            <span>0</span><b>{dayCount(days)}</b><span>{PROJECTION_MAX_DAYS}</span>
          </div>
        </div>
        <div className="projection-field">
          <label htmlFor={hoursId}>Hours per day</label>
          <input
            id={hoursId}
            type="range"
            min={0}
            max={PROJECTION_MAX_HOURS}
            step={HOURS_STEP}
            value={hours}
            aria-valuetext={hourCount(hours)}
            onChange={event => setHours(Number(event.target.value))}
          />
          <div className="projection-scale" aria-hidden="true">
            <span>0</span><b>{hourCount(hours)}</b><span>{PROJECTION_MAX_HOURS}</span>
          </div>
        </div>
        <output className="projection-result" htmlFor={`${daysId} ${hoursId}`} aria-live="polite">
          <span>New average</span>
          <strong>{hoursText(projection.projectedHours)}<small> hours/day</small></strong>
          <small>{changeText}, across {dayCount(projection.totalDays)}</small>
        </output>
      </div>
    </section>
  );
}
