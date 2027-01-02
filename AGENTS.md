# AGENTS.md

Working notes for anyone — human or agent — changing this repo. The
[README](README.md) covers installing and building; this file covers the rules
the code encodes, especially the ones that look like bugs but are not.

## What the app is

An Electron desktop dashboard that reads the Mark Walker Practice Log from a
public Google Sheet and renders a 365-day practice heatmap plus summary stats.
There is no backend and no database. The sheet is the only source of truth;
everything under `userData` is a cache.

## The Practice Log sheet layout

Fetched as `range=A:E` through the Google Visualization (GViz) endpoint.

| Column | Meaning |
| --- | --- |
| A | Day number within the period (integer, 1–365). Present only on a day's header row. |
| B | Calendar date for that day. May be blank. |
| C | Practiced item description. |
| D | *(unused)* |
| E | Minutes practiced for that item row. Blank means 0. |

A day is one header row (column A filled) followed by any number of item rows
(column A blank). A day's minutes are the sum of column E across its item rows.

**The GViz feed drops blank rows**, so a position in it is not a sheet row
number. **Go to Practice Log** opens at the latest day with practice time, so
it reads the CSV export instead, which keeps every row
(`findLatestEntryRows`).

## Period formulas — canonical

These are the definitions the app must implement. They are **calendar** facts.
They must never depend on whether the sheet happens to carry a row for a day.

Let `periodStart` be day 1 of the log and `today` be the viewer's local
calendar date.

```
elapsed   = clamp(daysBetween(periodStart, today) + 1, 0, 365)

practiced = days in [day 1 .. today] where minutes > 0
off       = days in [day 1 .. today] where minutes === 0   (blank, or no row at all)
remaining = days in [tomorrow .. day 365]                  = 365 - elapsed

average   = (sum of minutes over [day 1 .. today]) / elapsed
minimum   = min(minutes) over practiced days only
maximum   = max(minutes) over practiced days only
```

Implemented in [`app/practice-metrics.ts`](app/practice-metrics.ts).

The projection card at the bottom of the dashboard extends the same average:

```
projected = (sum of minutes over [day 1 .. today] + addedDays × hours × 60)
            / (elapsed + addedDays)
```

`addedDays` is 0–30 and `hours` 0–8, clamped in `projectDailyAverage`. It
uses the `average` population on purpose — with nothing added it equals the
Average the dashboard already shows, and added days at 0 hours count as days
off.

### Invariants

- `practiced + off + remaining === 365`, always. Guaranteed structurally:
  `off` and `remaining` are **derived** (`elapsed - practiced` and
  `365 - elapsed`). Do not compute them independently — that is how the three
  counts drift apart.
- `elapsed` is clamped at both ends. A period starting in the future reports
  `elapsed = 0`; one that has run past day 365 reports `elapsed = 365`,
  `remaining = 0`.
- Today is always an elapsed day. Before you practice, today counts as a day
  off, so the average dips each morning and recovers when you log. This is
  intentional — it is what keeps the 365 invariant exact.

### The average/range asymmetry is deliberate

`average` spans **all** elapsed days including days off. `minimum` and
`maximum` span **practice days only**. So `average` is routinely *below*
`minimum`, e.g. `{ minimum: 60, average: 15, maximum: 60 }`.

This is correct, not a bug. Averaging over practice days only would hide rest
days; taking the minimum over all days would report `0m` the moment you take a
single day off. Because the two live on different populations, the UI must not
render them as one ordered min → avg → max range — the daily card shows
Shortest/Longest as a range and states the average separately with its
denominator spelled out.

**Do not "fix" this by unifying the populations.**

## Time zones

Practice Log dates are time-zone-free calendar dates, so every date in the app
is normalized to **UTC** — `calendarDate`, `calendarDateKey`, and
`formatCalendarDate` in [`app/calendar-date.ts`](app/calendar-date.ts) all pin
to UTC deliberately.

**`today` is the single exception and must come from the local clock.** Use
`localCalendarDateKey()`, never `calendarDateKey(new Date())`. At 19:30 in
Los Angeles the latter already reports tomorrow, which would age the period
forward a day every evening and manufacture a phantom day off.

## Parser rules

In [`app/practice-sheet.ts`](app/practice-sheet.ts):

- **One definition of a day-header row**, `isDayNumber`: column A holds an
  integer in 1–365. The header scan and the item loop **must** share it. When
  they disagreed — the scan requiring 1–365, the loop breaking on any number —
  a totals row or a typo ended a day early and silently discarded every item
  row after it. If you touch either site, touch both.
- **A number in column A that is not a day number** → the row is skipped and a
  warning is emitted. It deliberately does not end the day (that was the bug)
  and its column-E value is deliberately not counted (that would inflate the
  day instead). Repeated identical warnings are collapsed.
- **Blank column E** → 0 minutes for that item row.
- **Blank column B with no practice** → the row is dropped from `data`
  entirely. Harmless: the metrics layer reconstructs every elapsed day from the
  calendar and fills gaps with 0, so a dropped row and an explicit zero row
  produce identical summaries. There is a test asserting exactly that.
- **Blank column B with practice** → the date is inferred from the day number
  and a user-visible `warning` is emitted.
- **Hard failures** throw `PracticeSheetError("invalid_source", …)`: duplicate
  day number, duplicate date, a date that disagrees with its day number, an
  invalid date, negative minutes. Because negatives throw, minutes reaching the
  metrics layer are always `>= 0`, so `> 0` and `=== 0` form a clean partition.
- `periodStart` is derived from the day-number/date relationship and travels on
  the payload. **Do not re-derive the window start from the earliest date in
  `data`** — those diverge whenever leading days are skipped. The fallback to
  the earliest date exists only for payloads cached before the field existed.

## Development environment

`pnpm dev` runs unpackaged, which `app.isPackaged` detects. Two things follow
from that, both in [`electron/dev-environment.ts`](electron/dev-environment.ts)
and both inert in a packaged app:

- **userData is redirected** to `Practice Activity-dev`, so development cannot
  overwrite the installed app's settings or cache. This runs at module scope in
  `main.ts` because Electron resolves userData before `whenReady`.
- **The Practice Log can be overridden**, by `PRACTICE_SHEET_URL` in the
  environment or in `.env.local` / `.env`, in that precedence order. When set it
  wins for the whole run: `configurePracticeLog` still writes, but
  `resolveSettings` layers the override on top of what it wrote.

The selection logic lives in [`electron/dev-sheet.ts`](electron/dev-sheet.ts),
which imports nothing from `electron` so it can be unit tested in plain Node.
Keep it that way; the electron-facing wrapper is what holds the `isPackaged`
gate and the filesystem reads.

## Code signing

`forge.config.cjs` picks its signing mode from the environment. With no
`APPLE_SIGNING_IDENTITY` it ad-hoc signs, which is what keeps `pnpm make`
working on a machine with no certificate. With one, it signs for real and
**must** also find notarization credentials — the config throws otherwise,
because a signed but un-notarized build still warns users and that failure is
invisible until someone downloads it.

Do not add `optionsForFile` to the real-signing branch. `@electron/osx-sign`
defaults to hardened runtime, a secure timestamp, and the Electron entitlements
its helpers need; notarization rejects builds missing any of them, and the
ad-hoc branch deliberately disables the first two for local builds only.

Forge notarizes and staples the `.app`. The disk image is built afterwards and
needs its own ticket, which
[`scripts/notarize-disk-images.cjs`](scripts/notarize-disk-images.cjs) attaches
in a `postMake` hook. Both matter: the app ticket clears launch, the disk image
ticket clears the download.

## Releases

A `release: patch|minor|major` label on a merged pull request cuts a release
(see the README). Two parts of that look redundant and are not:

- **`release-label.yml` starts `release.yml` with `gh workflow run` even though
  it has just pushed a tag.** A tag pushed with `GITHUB_TOKEN` triggers no
  workflows, so the tag push alone would build nothing. `workflow_dispatch`
  is the documented exception. Keep the `workflow_dispatch` trigger in
  `release.yml`, and its guard that the run is on a `v*` tag.
- **`bump-version.mjs` throws when a file no longer contains the old
  version.** Rewording one of those lines must break the release, not ship
  an installer whose About text or download link still names the old version.
  If the version gets spelled in a new file, add it to `FILES` in the script.
- **`Don't Deploy` is only a marker.** `dont-deploy-label.yml` keeps it on
  every pull request without a release label and off every one with one;
  `release-label.yml` never reads it. The labeler runs on `pull_request`, not
  `pull_request_target`, which GitHub blocks on public repositories by
  default: its first version used it and failed to start. Dependabot's pull
  requests still get a write token because the job asks for one; pull
  requests from forks cannot, so the job skips them. Removing the label by
  hand from a non-release pull request just brings it back.

### Label the pull requests you open

When you open a pull request, choose its release level and set the label in the
same command:

```bash
gh pr create --label "release: minor" …
```

Judge what someone running the installed Mac app would receive, not the size
of the diff:

- **`release: major`**: they lose something or must act. A removed feature,
  saved settings the new version cannot read, a dropped macOS version, a
  changed sheet layout.
- **`release: minor`**: a new capability they can see or use.
- **`release: patch`**: a fix, a visible tweak, or a change to dependencies or
  internals that ships in the app.
- **No label**: nothing in the Mac app changes. Docs, tests, CI, comments, and
  anything only in `ios/`, which is installed from Xcode. The workflow adds
  `Don't Deploy`; do not add it yourself.

Between two levels, choose the lower. Set only one: `release-label.yml` fails
on two. If later commits change the answer, swap the label, unless the user
has changed it since. Merging a labeled pull request publishes it to every
installed copy, so tell the user which level you chose and why.

## Auto-update

Installed copies update through Electron's `autoUpdater` (Squirrel) against
[update.electronjs.org](https://github.com/electron/update.electronjs.org),
which serves this public repository's GitHub Releases. Things that look
arbitrary but are load-bearing:

- **The update zip's name.** The service picks the macOS update by a name
  matching `-darwin-universal.zip`, which `scripts/build-release.mjs` sets.
- **The feed always asks for `darwin-universal`.** That is the only Mac build
  shipped, so naming it avoids relying on the server's fallback from
  `darwin-arm64`.
- **One check at a time.** Squirrel.Mac downloads again on every check that
  finds an update, so `updater.ts` starts no check while one is running or an
  update is waiting to install.
- **Background checks never open a dialog.** Only a check from the menu
  reports "up to date" or an error. A downloaded update shows as the top-bar
  button, which is the whole of the background UI.
- **Packaged builds only.** Development never sets a feed. The
  `--update-available=<version>` flag fakes a downloaded update in
  development only.
- **Signing is a prerequisite.** Squirrel.Mac refuses an update whose
  signature does not match the installed app's, so an ad-hoc local build
  cannot update, and a release must keep the same Developer ID.

[`electron/update-feed.ts`](electron/update-feed.ts) imports nothing from
`electron`, so it can be unit tested in plain Node, as with `dev-sheet.ts`.

## iPhone app and widget

`ios/` is a SwiftUI app with a WidgetKit extension. Everything above about the
sheet and the period applies to it too: `ios/PracticeKit` is a line-for-line
port of `app/practice-sheet.ts` and `app/practice-metrics.ts`.

- **Change both ports together.** `tests/fixtures/parity-sheet.gviz.txt` is a
  Practice Log covering the parser's edge cases, and
  `tests/fixtures/parity-expected.json` is what the TypeScript code makes of
  it. `tests/parity.test.mjs` fails when the TypeScript output changes;
  regenerate the file with `pnpm parity:write`, then make
  `ios/PracticeKit/Tests/PracticeKitTests/ParityTests.swift` pass. Extend the
  fixture when you add a parser rule.
- **Dates are civil dates.** `CalendarDay` does day arithmetic on
  `yyyy-MM-dd` keys without `Date` or `Calendar`, the Swift form of pinning to
  UTC. `CalendarDay.localKey()` is the one exception, and the only way to get
  today.
- **The App Group is how the widget sees the app's settings.** The app saves
  the sheet link and the cached payload in `group.com.practiceactivity.ios`;
  the widget reads them there. The identifier appears in
  `PracticeStore.appGroup` and in `ios/project.yml`, and both must match.
- **Entitlements come from `project.yml`.** XcodeGen writes the
  `.entitlements` files, so they are not committed. A hand-written file was
  once overwritten with an empty one: the build still succeeded, but the app
  and the widget each got their own storage, and the widget asked to be
  connected forever.
- **The widget gallery shows sample data on purpose.** `getSnapshot` uses it
  when `context.isPreview`, so the gallery never waits on the network.
- **The daily card keeps the average apart from the range**, as on the
  desktop, in `DashboardView`.
- **CI:** the `ios` job in `ci.yml` runs the Swift tests and an unsigned
  simulator build on macOS, only when a pull request touches `ios/`, the
  parity fixture or `ci.yml`; a Linux `ios-scope` job decides. A TypeScript
  parser change reaches the iOS job through the fixture, which
  `tests/parity.test.mjs` forces you to regenerate. `package.yml` skips
  changes confined to `ios/`, which cannot affect the Mac app.

## User guide

[`docs/manual.html`](docs/manual.html) is the source of
[`docs/Practice-Activity-Manual.pdf`](docs/Practice-Activity-Manual.pdf), and
both are committed. A change to what a user sees belongs in it. Its drawings are
made by the script at the end of the file, with made-up practice numbers; keep
real sheet data and links out. Rebuild the PDF from the repository root, then
look through every page, since nothing wraps or reflows the drawings:

```bash
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless --no-pdf-header-footer --print-to-pdf="$PWD/docs/Practice-Activity-Manual.pdf" "file://$PWD/docs/manual.html"
```

## Conventions

- **The React rule sets are scoped to renderer files under `app/**`** in
  [`eslint.config.mjs`](eslint.config.mjs). Applied repo-wide,
  `react-hooks/rules-of-hooks` treats any `use…` function as a hook, so a
  main-process helper named `useSomething` failed lint in a file React never
  loads. Add new renderer directories to `REACT_FILES`, and expect no React
  linting outside them. The renderer entry is [`app/renderer.tsx`](app/renderer.tsx);
  [`index.html`](index.html) remains at the project root because it is Vite's
  renderer entry document.
- **Vite configuration lives under `config/`.** Main and preload builds share
  [`config/vite.node.config.ts`](config/vite.node.config.ts), while the renderer
  uses [`config/vite.renderer.config.ts`](config/vite.renderer.config.ts).
  Keep the explicit paths in [`forge.config.cjs`](forge.config.cjs) and the
  `config/**/*.ts` inclusion in [`tsconfig.json`](tsconfig.json) in sync if
  these files move.
- **Browser support:** the renderer only ever runs in the Chromium bundled
  with the pinned Electron version. Use any web platform feature that
  Chromium supports without fallbacks or polyfills; there is no other browser
  to degrade for.
- **Relative value imports between app modules need an explicit TypeScript
  extension (`.ts` or `.tsx`).** Tests run under
  `node --experimental-strip-types`, which does not do extensionless resolution.
  `import type` is erased before the resolver runs, so type-only imports may
  stay extensionless. `allowImportingTsExtensions` is enabled in `tsconfig.json`
  for this reason.
- **`summarizePracticePeriod` takes an injectable `today`.** Always pass a fixed
  date in tests; a test that lets it read the wall clock will rot within a day.
- **The pnpm version is pinned in `package.json` `packageManager`.** CI reads it
  rather than naming a version, so it cannot drift from what you run locally.
  It once did: CI installed with pnpm 10 while development used pnpm 11. Change
  it with `corepack use pnpm@<version>` so the integrity hash stays correct.
- Quality gates, all currently clean:
  ```bash
  pnpm test && pnpm typecheck && pnpm lint
  ```
  Enforced by [`.github/workflows/ci.yml`](.github/workflows/ci.yml) on every
  pull request (not again on the merge to `main`), against Node 22 (the `engines` floor)
  and Node 24. CI sets `ELECTRON_SKIP_BINARY_DOWNLOAD=1`: the gates need
  Electron's bundled type definitions but never its platform binary, because
  nothing the tests import reaches `electron/`. The same workflow runs
  actionlint on `.github/workflows/`. Release workflows only run after a
  merge, so a mistake in them would otherwise first show up mid-release.
- **Every pull request is packaged** by
  [`package.yml`](.github/workflows/package.yml): `pnpm release:mac` on a macOS
  runner, ad-hoc signed, then a check of the artifact names and the universal
  binary, then a **launch test**: `scripts/smoke-test.mjs` opens the app from
  the update zip with `--smoke-test=<dir>`, a temporary settings folder holding
  a sample cached Practice Log. The app runs offline, so it opens the
  dashboard from that cache, and
  [`electron/smoke-test.ts`](electron/smoke-test.ts) checks for the 365 heatmap
  days, the summary, the projection, and no renderer console errors. This is
  what catches a dependency update that builds but breaks at runtime. The
  heatmap legend also uses `.cell`, so the test counts `button.cell` only.
  The workflow decides inside the job whether a change can affect the app,
  instead of using a `paths-ignore` filter, so the check always reports and
  could be made required. A workflow skipped by a path filter never reports,
  and a required check that never reports blocks the merge. It is not
  required today: a rule requiring it would also block the release
  workflow's version-bump push to `main`, and a personal-account repository
  cannot exempt GitHub Actions from that rule. A labeled merge bumps and tags the version *before* the release
  build runs, so a packaging failure discovered only there leaves a tag with
  no release. That is what happened to v1.2.0. The release workflow itself
  builds the signed, notarized installer on a macOS runner. The app is macOS
  only: Windows builds were dropped after 1.1.1, along with Squirrel and the
  Windows installer test.
- **Third-party actions are pinned to a commit SHA** (with the version in a
  comment); `actions/*` use major tags. Dependabot
  ([`.github/dependabot.yml`](.github/dependabot.yml)) moves both weekly. The
  release workflow handles signing secrets, which is why the third-party pin
  matters.

## Invariants worth not breaking

- **`PRACTICE_PERIOD_DAYS` bounds both the window and the valid day number.**
  Because day numbers are capped at it and every date is pinned to
  `periodStart + (day - 1)`, parsed data can never fall outside the window the
  dashboard renders — which is why "Total practice time" and the heatmap
  cannot disagree. Both sides import the one constant from
  [`app/practice-data.ts`](app/practice-data.ts); do not re-spell 365.
- **`checkedAt` is always present.** Nothing produces a null, so the footer has
  no "unknown time" branch. If you add a payload source, give it a timestamp.
- **`today` is state, not a render-time read.** The dashboard re-arms a
  timeout at each local midnight. Anything deriving from today must depend on
  that state so it re-renders at the rollover.

## Known open issues

- **Go to Practice Log opens at the top of the sheet in iPhone Safari.**
  Google's mobile web page ignores the `range` in the link. The Google Sheets
  app honors it, and so do desktop browsers. The `htmlview` page scrolled to the
  rows in Safari, but it is view-only, so it was not used.

Add new findings here rather than letting them live only in a pull request
description. Everything raised by the review that produced this file has been
resolved.
