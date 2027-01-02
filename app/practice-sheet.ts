import { PRACTICE_PERIOD_DAYS, type PracticeDay } from "./practice-data.ts";

export type SheetCell = { v?: unknown; f?: string } | null | undefined;
export type SheetRow = { c?: SheetCell[] };
export type PracticeDataErrorCode =
  | "not_configured"
  | "source_unavailable"
  | "invalid_source"
  | "refresh_failed";

export type PracticePayload = {
  data: PracticeDay[];
  /** Day 1 of the Practice Log, derived from the sheet's own day numbering. */
  periodStart: string | null;
  totalHours: number;
  live: boolean;
  checkedAt: string;
  error: { code: PracticeDataErrorCode; message: string } | null;
  warnings: string[];
};

export class PracticeSheetError extends Error {
  public readonly code: Exclude<PracticeDataErrorCode, "refresh_failed" | "not_configured">;

  constructor(
    code: Exclude<PracticeDataErrorCode, "refresh_failed" | "not_configured">,
    message: string,
  ) {
    super(message);
    this.name = "PracticeSheetError";
    this.code = code;
  }
}

function cellNumber(cell: SheetCell) {
  const raw = cell?.v;
  if (raw === null || raw === undefined || raw === "") return null;
  const value = Number(raw);
  return Number.isFinite(value) ? value : null;
}

/**
 * The single definition of a day-header row. Both the header scan and the item
 * loop below must agree on this: when they disagreed, a stray number in
 * column A ended a day early and silently discarded every item row after it.
 *
 * Bounding day numbers by PRACTICE_PERIOD_DAYS is what guarantees every parsed
 * date lands inside the summary window, since each date is pinned to
 * periodStart + (day - 1). Keep the two tied to the same constant.
 */
function isDayNumber(value: number) {
  return Number.isInteger(value) && value >= 1 && value <= PRACTICE_PERIOD_DAYS;
}

function cellText(cell: SheetCell) {
  const raw = cell?.f ?? cell?.v;
  return typeof raw === "string" && raw.trim() ? raw.trim() : null;
}

function isoDate(year: number, month: number, day: number) {
  const date = new Date(Date.UTC(year, month - 1, day));
  if (
    date.getUTCFullYear() !== year
    || date.getUTCMonth() !== month - 1
    || date.getUTCDate() !== day
  ) return null;
  return date.toISOString().slice(0, 10);
}

function parseDate(cell: SheetCell) {
  const raw = typeof cell?.v === "string" ? cell.v : "";
  const serialized = raw.match(/^Date\((\d+),(\d+),(\d+)\)$/);
  if (serialized) {
    return isoDate(
      Number(serialized[1]),
      Number(serialized[2]) + 1,
      Number(serialized[3]),
    );
  }

  const displayed = cell?.f?.match(/^(\d{1,2})[-/]((?:\d{1,2}))[-/](\d{2,4})$/);
  if (!displayed) return null;
  const year = Number(displayed[3]) < 100 ? 2000 + Number(displayed[3]) : Number(displayed[3]);
  return isoDate(year, Number(displayed[1]), Number(displayed[2]));
}

export function parseGvizRows(text: string) {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start < 0 || end < start) {
    throw new PracticeSheetError("invalid_source", "Google Sheets returned an invalid response");
  }

  try {
    const parsed = JSON.parse(text.slice(start, end + 1)) as { table?: { rows?: unknown } };
    if (!Array.isArray(parsed.table?.rows)) throw new Error("Missing table rows");
    return parsed.table.rows as SheetRow[];
  } catch (error) {
    if (error instanceof PracticeSheetError) throw error;
    throw new PracticeSheetError("invalid_source", "Google Sheets returned an invalid response");
  }
}

export function parsePracticeDays(rows: SheetRow[]) {
  const headers = rows.flatMap((row, index) => {
    const cells = row.c ?? [];
    const day = cellNumber(cells[0]);
    if (day === null || !isDayNumber(day)) return [];
    return [{ index, day, date: parseDate(cells[1]), rawDate: cellText(cells[1]) }];
  });

  const datedHeaders = headers.filter(
    (header): header is typeof header & { date: string } => Boolean(header.date),
  );
  if (!datedHeaders.length) {
    throw new PracticeSheetError("invalid_source", "No dated practice days were found");
  }

  const anchor = datedHeaders[0];
  const periodStart = Date.parse(`${anchor.date}T00:00:00Z`) - (anchor.day - 1) * 86_400_000;
  const seenDays = new Set<number>();
  const seenDates = new Set<string>();
  const data: PracticeDay[] = [];
  const warnings: string[] = [];

  for (const header of headers) {
    if (seenDays.has(header.day)) {
      throw new PracticeSheetError("invalid_source", `Day ${header.day} appears more than once`);
    }
    seenDays.add(header.day);

    if (header.rawDate && !header.date) {
      throw new PracticeSheetError("invalid_source", `Day ${header.day} has an invalid date`);
    }

    let minutes = 0;
    const items: string[] = [];
    for (let index = header.index + 1; index < rows.length; index += 1) {
      const dayColumn = cellNumber(rows[index].c?.[0]);
      if (dayColumn !== null) {
        if (isDayNumber(dayColumn)) break;
        // A totals row, a section marker, or a typo. Skipping it keeps the
        // day's remaining item rows attached to the day, and counting its
        // column-E value would inflate the day instead.
        warnings.push(`Day ${header.day}: ignored a row whose day column reads ${dayColumn}`);
        continue;
      }
      const value = cellNumber(rows[index].c?.[4]);
      if (value === null) continue;
      if (value < 0) {
        throw new PracticeSheetError("invalid_source", `Day ${header.day} contains negative practice time`);
      }
      minutes += value;
      const item = cellText(rows[index].c?.[2]);
      if (value > 0 && item && !items.includes(item)) items.push(item);
    }

    const expectedDate = new Date(periodStart + (header.day - 1) * 86_400_000)
      .toISOString()
      .slice(0, 10);
    if (header.date && header.date !== expectedDate) {
      throw new PracticeSheetError("invalid_source", `Day ${header.day} does not match its calendar date`);
    }

    // A blank column-B cell with no practice remains a future day. If minutes
    // exist, preserve the practice entry and expose the inferred date as a
    // visible warning.
    if (!header.date && minutes === 0) continue;
    const resolvedDate = header.date ?? expectedDate;
    if (!header.date) {
      warnings.push(`Day ${header.day} has practice time but no date; using ${resolvedDate}`);
    }
    if (seenDates.has(resolvedDate)) {
      throw new PracticeSheetError("invalid_source", `Date ${resolvedDate} appears more than once`);
    }
    seenDates.add(resolvedDate);
    data.push({ date: resolvedDate, minutes, items });
  }

  return {
    data,
    // Identical anomalies repeated down a column would otherwise flood the UI.
    warnings: [...new Set(warnings)],
    periodStart: new Date(periodStart).toISOString().slice(0, 10),
  };
}

export function calculateTotalHours(data: PracticeDay[]) {
  return data.reduce((sum, day) => sum + day.minutes, 0) / 60;
}

function parseSheetUrl(sheetUrl: string) {
  let url: URL;
  try {
    url = new URL(sheetUrl);
  } catch {
    throw new PracticeSheetError("invalid_source", "Enter a valid Google Sheets sharing URL");
  }

  const id = url.pathname.match(/^\/spreadsheets\/d\/([^/]+)/)?.[1];
  if (url.hostname !== "docs.google.com" || !id) {
    throw new PracticeSheetError(
      "invalid_source",
      "The URL must be a Google Sheets sharing URL",
    );
  }

  const hash = new URLSearchParams(url.hash.replace(/^#/, ""));
  const gid = url.searchParams.get("gid") ?? hash.get("gid") ?? "0";
  return { id: encodeURIComponent(id), gid: encodeURIComponent(gid) };
}

export function buildSheetDataFeed(sheetUrl: string) {
  const { id, gid } = parseSheetUrl(sheetUrl);
  return `https://docs.google.com/spreadsheets/d/${id}/gviz/tq?tqx=out:json&gid=${gid}&range=A:E`;
}

/** A block of rows in the sheet, numbered from 1 as Google Sheets does. */
export type SheetRowRange = { firstRow: number; lastRow: number };

/**
 * The Practice Log's tab in Google Sheets, rebuilt from its parts rather than
 * opened as saved, so only a docs.google.com https URL ever reaches the
 * browser. Given rows, the sheet opens scrolled to them with them selected.
 */
export function buildSheetViewUrl(sheetUrl: string, rows?: SheetRowRange | null) {
  const { id, gid } = parseSheetUrl(sheetUrl);
  const range = rows ? `&range=A${rows.firstRow}:E${rows.lastRow}` : "";
  return `https://docs.google.com/spreadsheets/d/${id}/edit#gid=${gid}${range}`;
}

export function buildSheetExportUrl(sheetUrl: string) {
  const { id, gid } = parseSheetUrl(sheetUrl);
  return `https://docs.google.com/spreadsheets/d/${id}/export?format=csv&gid=${gid}`;
}

/** Splits CSV into rows of cells. A quoted cell may hold commas and newlines. */
function parseCsvRows(text: string) {
  const rows: string[][] = [];
  let row: string[] = [];
  let value = "";
  let quoted = false;

  for (let index = 0; index < text.length; index += 1) {
    const char = text[index];
    if (quoted) {
      if (char !== '"') value += char;
      else if (text[index + 1] === '"') {
        value += '"';
        index += 1;
      } else quoted = false;
    } else if (char === '"') quoted = true;
    else if (char === ",") {
      row.push(value);
      value = "";
    } else if (char === "\n") {
      rows.push([...row, value]);
      row = [];
      value = "";
    } else if (char !== "\r") value += char;
  }

  if (value || row.length) rows.push([...row, value]);
  return rows;
}

/**
 * The rows of the latest day with practice time: its header row through its
 * last row with minutes. This reads the CSV export because the GViz feed drops
 * blank rows, so positions in it are not sheet row numbers.
 */
export function findLatestEntryRows(csv: string): SheetRowRange | null {
  let header: { day: number; row: number } | null = null;
  let latest: (SheetRowRange & { day: number }) | null = null;

  for (const [index, cells] of parseCsvRows(csv).entries()) {
    const dayColumn = cellNumber({ v: cells[0] });
    if (dayColumn !== null) {
      if (isDayNumber(dayColumn)) header = { day: dayColumn, row: index + 1 };
      continue;
    }
    if (header && Number(cells[4]) > 0 && (!latest || header.day >= latest.day)) {
      latest = { day: header.day, firstRow: header.row, lastRow: index + 1 };
    }
  }

  return latest && { firstRow: latest.firstRow, lastRow: latest.lastRow };
}

/**
 * Where "Go to Practice Log" leads: the latest filled-in day, or the top of
 * the tab when the sheet cannot be read or has no practice yet.
 */
export async function fetchLatestEntryViewUrl(
  fetcher: typeof fetch,
  sheetUrl: string,
  timeoutMs = 5_000,
) {
  try {
    const response = await fetcher(buildSheetExportUrl(sheetUrl), {
      cache: "no-store",
      signal: AbortSignal.timeout(timeoutMs),
    });
    if (response.ok) {
      return buildSheetViewUrl(sheetUrl, findLatestEntryRows(await response.text()));
    }
  } catch {
    // Offline or slow: still open the sheet.
  }
  return buildSheetViewUrl(sheetUrl);
}

export async function fetchPracticePayload(
  fetcher: typeof fetch,
  dataUrl: string,
  timeoutMs = 10_000,
): Promise<PracticePayload> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const options: RequestInit = {
      headers: { "user-agent": "PracticeActivityDashboard/1.0" },
      cache: "no-store",
      signal: controller.signal,
    };
    const dataResponse = await fetcher(dataUrl, options);
    if (!dataResponse.ok) {
      const message = [401, 403, 404].includes(dataResponse.status)
        ? "The Practice Log is not shared as Anyone with the link · Viewer"
        : "The live sheet is temporarily unavailable";
      throw new PracticeSheetError("source_unavailable", message);
    }

    const responseText = await dataResponse.text();
    if (responseText.includes("accounts.google.com") || responseText.includes("ServiceLogin")) {
      throw new PracticeSheetError(
        "source_unavailable",
        "The Practice Log is not shared as Anyone with the link · Viewer",
      );
    }

    const dataRows = parseGvizRows(responseText);
    const { data, warnings, periodStart } = parsePracticeDays(dataRows);
    return {
      data,
      periodStart,
      totalHours: calculateTotalHours(data),
      live: true,
      checkedAt: new Date().toISOString(),
      error: null,
      warnings,
    };
  } catch (error) {
    if (error instanceof PracticeSheetError) throw error;
    throw new PracticeSheetError("source_unavailable", "The live sheet is temporarily unavailable");
  } finally {
    clearTimeout(timeout);
  }
}
