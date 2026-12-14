/** Whole hours and leftover minutes, after rounding to the nearest minute. */
export function durationParts(minutes: number) {
  const rounded = Math.round(minutes);
  return { hours: Math.floor(rounded / 60), minutes: rounded % 60 };
}

/** "1 hour 5 minutes", "2 hours", "45 minutes", "0 minutes". */
export function durationText(minutes: number) {
  const parts = durationParts(minutes);
  const hours = parts.hours ? `${parts.hours} ${parts.hours === 1 ? "hour" : "hours"}` : "";
  const remainingMinutes = parts.minutes || !parts.hours
    ? `${parts.minutes} ${parts.minutes === 1 ? "minute" : "minutes"}`
    : "";
  return [hours, remainingMinutes].filter(Boolean).join(" ");
}
