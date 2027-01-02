# Practice Activity

[![CI](https://github.com/travishuff/practice-activity-dashboard/actions/workflows/ci.yml/badge.svg)](https://github.com/travishuff/practice-activity-dashboard/actions/workflows/ci.yml)

## Download the installer

[**Download Practice Activity v1.4.2 for macOS (.dmg) →**](https://github.com/travishuff/practice-activity-dashboard/releases/download/v1.4.2/Practice-Activity-v1.4.2-macOS-universal.dmg)

The installer works on both Apple Silicon and Intel Macs. Practice Activity
is macOS only; versions up to 1.1.1 also shipped a Windows installer, which is
no longer built. You can also
[view all releases](https://github.com/travishuff/practice-activity-dashboard/releases).

Practice Activity is a desktop dashboard for the Mark Walker Practice Log.
It reads the existing Google Sheets layout and displays a 365-day practice
heatmap and summary that you refresh on demand.

[**Read the user guide (PDF) →**](docs/Practice-Activity-Manual.pdf)

## Install on macOS

The release artifact is a universal `.dmg` that works on Apple Silicon and Intel
Macs. It is signed with a Developer ID certificate and notarized by Apple, so it
opens without any security prompts or workarounds.

1. Open `Practice Activity.dmg`.
2. Drag **Practice Activity** into **Applications**.
3. Open the app.
4. Follow the first-run instructions to **share and connect the Practice Log**.

The installed app includes its own runtime. End users do not need Node.js,
pnpm, Terminal, or this source repository.

## Updates

Practice Activity keeps itself up to date. It checks for a new version shortly
after it opens and about once a day after that, and downloads it in the
background. When the download finishes, an **Update to v…** button appears at
the top of the dashboard. Click it to see what changed, then choose
**Restart Now**, or **Later** to have the update installed the next time you
open the app.

To check right away, choose **Check for Updates…** from the **Practice
Activity** menu. Turn off **Check for
Updates Automatically** in the same menu to stop the background checks.

Versions before 1.3.0 have no updater, so install 1.3.0 or later by hand once.

## Connect a Practice Log

During first-run setup, the app explains how to make the Google Sheet readable:

1. Open the Mark Walker Practice Log in Google Sheets.
2. Click **Share**.
3. Under **General access**, choose **Anyone with the link**.
4. Keep the role set to **Viewer**.
5. Click **Copy link** and paste it into Practice Activity.

The app tests the URL and sheet layout before saving it.
You can also enter your name during setup to display it in the app heading; the
field is optional and a blank value keeps the heading as **Practice Activity**.

Anyone with the link can view the sheet, including practiced items in column C.
Viewer access does not allow them to edit it. Some managed Google Workspace
accounts may prevent link sharing.

Use **Change Practice Log** in the app to connect a different sheet. Settings and
the most recent successful response are stored in the current user's app data
directory. Cached data is associated with its exact sheet URL so data from a
previous sheet is never used for a new one.

Use **Refresh** above the heatmap whenever you want to load the latest changes
from Google Sheets. The dashboard does not refresh automatically.

**Go to Practice Log** opens the sheet in your browser at the latest day that has
minutes entered, with that day selected. The app reads the sheet when you click,
so it finds entries you have not refreshed yet, and it can take a second or two.
If it cannot read the sheet, or nothing has been logged, the sheet opens at the
top.

## What the dashboard shows

The Practice Log covers a 365-day period beginning at day 1 of the sheet. Every
day in that period falls into exactly one of three counts, decided by the
calendar rather than by whether the sheet has a row for it:

- **Practice days** — day 1 through today, where practice time is above zero.
- **Days off** — day 1 through today, where practice time is zero. A day left
  blank, or with no row at all, counts here.
- **Remaining** — tomorrow through day 365.

The three always add up to 365.

**Daily practice range** shows the shortest and longest of your practice days,
and states the average separately because the two are measured over different
sets: the average spans every day since you started, including days off, so it
usually sits below the shortest practice day. The card spells out both
denominators.

Today counts as a day off until you log practice, so the average dips each
morning and recovers when the sheet is updated.

**Projected daily average**, at the bottom, answers "what if": choose up to 30
more days and up to 8 hours per day, and it shows the daily average, in hours
and minutes, that you would reach, starting from the same Average shown above.

## Development

Requires Node.js 22.13 or newer. The pnpm version is pinned in `package.json`
under `packageManager`; `corepack` will honour it automatically, and CI uses the
same value.

```bash
pnpm install
pnpm dev
```

The development command opens the Electron application with Vite hot reload.

Development builds never update themselves. To see the update button without
publishing a release, pretend one has downloaded:

```bash
pnpm dev -- --update-available=9.9.9
```

### Choosing a Practice Log in development

`pnpm dev` keeps its settings and cache in a separate `Practice Activity-dev`
directory, so working on the app never touches the installed app's saved
Practice Log.

To point development at a particular sheet, copy the example file and fill it
in:

```bash
cp .env.example .env.local
```

`.env.local` is git-ignored. To use a different sheet for a single run without
editing it, set the variable inline:

```bash
PRACTICE_SHEET_URL="https://docs.google.com/spreadsheets/d/other/edit" pnpm dev
```

The environment variable wins over `.env.local`, which wins over whatever the
dev setup wizard last saved. While an override is set it applies for the whole
run, so **Change Practice Log** still writes to dev settings but the override
is what loads; unset it to exercise the first-run setup wizard. A packaged app
ignores all of this.

Quality checks:

```bash
pnpm test
pnpm typecheck
pnpm lint
pnpm package
```

The first three run in CI on every pull request,
against Node 22 and Node 24, alongside
[actionlint](https://github.com/rhysd/actionlint) on the workflow files. Every
pull request is also packaged on a macOS runner by
[`package.yml`](.github/workflows/package.yml), unsigned, so a build that
would fail at release time fails before it merges. The built app is then
launched with sample data to check that the dashboard actually renders. To run
that launch test locally:

```bash
pnpm package
pnpm smoke-test "out/Practice Activity-darwin-arm64/Practice Activity.app"
``` Signed, notarized
installers are built only by the release workflow, from a version tag.
Dependabot opens weekly pull requests for GitHub Actions and npm updates.

## Code signing

macOS release builds are signed with a **Developer ID Application** certificate
and notarized by Apple. The app is signed, notarized and stapled during
packaging, and the disk image is notarized and stapled after it is built, so a
downloaded installer clears Gatekeeper without contacting Apple.

Signing is opt-in through the environment. When `APPLE_SIGNING_IDENTITY` is
unset, builds are ad-hoc signed and run only on the machine that made them, so
no certificate is needed for day-to-day development.

| Variable | Purpose |
| --- | --- |
| `APPLE_SIGNING_IDENTITY` | Full certificate name, e.g. `Developer ID Application: Travis Huff (TEAMID1234)` |
| `APPLE_API_KEY` | Path to the App Store Connect `.p8` key file |
| `APPLE_API_KEY_ID` | Key ID for that key |
| `APPLE_API_ISSUER` | Issuer ID for that key |

An Apple ID may be used instead of an API key by setting `APPLE_ID`,
`APPLE_APP_SPECIFIC_PASSWORD` and `APPLE_TEAM_ID`. The API key is preferred: it
is scoped, revocable, and does not prompt for two-factor authentication.

Setting `APPLE_SIGNING_IDENTITY` without notarization credentials fails the
build rather than shipping a signed but un-notarized installer, which would
still warn users.

CI reads these from repository secrets: `MACOS_CERTIFICATE_P12` (base64 of the
exported `.p12`), `MACOS_CERTIFICATE_PASSWORD`, `APPLE_SIGNING_IDENTITY`,
`APPLE_API_KEY_P8` (base64 of the `.p8`), `APPLE_API_KEY_ID` and
`APPLE_API_ISSUER`. The release workflow imports the certificate into a
temporary keychain, verifies the finished installer with `stapler validate` and
`spctl --assess`, and deletes the credentials afterwards.

## Build installers locally

### macOS

Build a universal DMG and ZIP on a Mac:

```bash
pnpm make:mac
```

Artifacts are written under `out/make/`. DMG generation must run on macOS.

Without signing credentials in the environment this produces an ad-hoc-signed
build, which runs locally but is not distributable. Release builds are signed
and notarized in CI; see [Code signing](#code-signing).

For a faster architecture-specific local build:

```bash
pnpm make
```

## iPhone app and widget

`ios/` holds a small iPhone app and a Home Screen widget that read the same
Practice Log. The app connects to a sheet the way the desktop setup does and
shows the heatmap and summary. The widget comes in small, medium and large
sizes, plus Lock Screen sizes, showing today's practice, the current streak
and the heatmap.

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`). XcodeGen generates the project from
[`ios/project.yml`](ios/project.yml); the generated project is not committed.

```bash
pnpm ios:project
```

```bash
open ios/PracticeActivity.xcodeproj
```

Pick an iPhone simulator and press Run, then paste the Practice Log link into
the app.

**Go to Practice Log** works as it does on the desktop when the link opens in the
Google Sheets app. In Safari, Google's mobile page shows the top of the sheet
instead.

To install on your own iPhone, set your Apple Developer team once. The
step-by-step version, including iPhone setup and adding the widgets, is in
[`ios/README.md`](ios/README.md).

```bash
cp ios/Config/Local.xcconfig.example ios/Config/Local.xcconfig
```

Put your team ID in that file (it is ignored by git), run `pnpm ios:project`
again, connect the iPhone, choose it in Xcode and press Run. Automatic signing
registers the app, the widget and their shared App Group. With a paid
developer account the install lasts a year; with a free account, 7 days.

To add the widget, touch and hold the Home Screen, tap **Edit**, then
**Add Widget**, and search for **Practice**. The widget requests no refresh
schedule: iOS refreshes it whenever it chooses. It rolls over to the new day
at midnight from the data it already has, and opening or refreshing the app
updates it right away.

`pnpm ios:test` runs the Swift tests. The iPhone app is not part of the
release workflow; build it from Xcode.

## Release versioning

Every published version includes a universal macOS DMG. Releases use
[Semantic Versioning](https://semver.org/) from `package.json` and matching
Git tags such as `v1.4.2`:

- patch (`0.1.1`) for fixes that do not change expected behavior
- minor (`0.2.0`) for new backward-compatible features
- major (`1.0.0`) for incompatible changes; `1.0.0` also marks the first stable release

To release, add one of the labels `release: patch`, `release: minor` or
`release: major` to a pull request before merging it. Claude Code sets the
label on the pull requests it opens, following the rules in
[AGENTS.md](AGENTS.md), so check it before you merge. On merge,
[`release-label.yml`](.github/workflows/release-label.yml) runs
[`scripts/bump-version.mjs`](scripts/bump-version.mjs), which updates the
version in `package.json`, `app/version.ts` and the README download links. It
then commits the bump to `main`, tags it, and starts the release workflow.
Pull requests without a release label release nothing, and
[`dont-deploy-label.yml`](.github/workflows/dont-deploy-label.yml) labels them
`Don't Deploy` so the pull request list shows it. Adding a release label takes
`Don't Deploy` off again.

To release by hand instead, set the version in those three files, commit, and
push the matching tag:

```bash
git tag v<version>
git push origin v<version>
```

The release workflow builds on a macOS runner, signs and notarizes the app,
verifies the disk image with Gatekeeper, creates the GitHub Release, and
uploads the DMG plus its SHA-256 checksum file. It rejects a tag that does not
match the version in `package.json`.

To prepare the same versioned artifacts locally, use `pnpm release:mac`. They
are written under
`out/release/v<version>/`; everything under `out/` is generated and is not
committed to Git.

Each release also carries the file the in-app updater downloads: a
`-darwin-universal.zip` of the notarized app. Installed copies find it through
[update.electronjs.org](https://github.com/electron/update.electronjs.org),
which serves updates from this public repository's GitHub Releases. The release
workflow checks the macOS zip the same way it checks the disk image.

## Architecture

Main process — Node, full privileges:

- `electron/main.ts`: application window, IPC validation, and external links
- `electron/preload.ts`: narrow, context-isolated renderer API
- `electron/practice-service.ts`: sheet refresh and cached-snapshot fallback
- `electron/settings-store.ts`: local settings and per-sheet cache
- `electron/dev-environment.ts`: development-only data directory and sheet
  override, inert in a packaged app
- `electron/dev-sheet.ts`: which Practice Log development should open
- `electron/updater.ts`: background update checks, the install prompt, and
  manual checks from the menu
- `electron/update-feed.ts`: the update feed URL and release-note formatting
- `electron/app-menu.ts`: the application menu, with the update commands

Renderer — sandboxed:

- `app/app.tsx`: top-level view state, from loading through setup to dashboard
- `app/setup-wizard.tsx`: first-run sharing and URL setup
- `app/activity-dashboard.tsx`: dashboard UI, manual refresh, midnight rollover
- `app/practice-metrics.ts`: the 365-day period statistics described above
- `app/calendar-date.ts`: time-zone-free calendar dates, plus today's local date
- `app/refresh-status.ts`: how the footer describes data freshness
- `app/update-button.tsx`: the top-bar button shown once an update is ready

Shared by both:

- `app/practice-sheet.ts`: Google GViz parsing, Practice Log validation, and
  where **Go to Practice Log** opens
- `app/electron-api.ts`: the typed IPC contract and payload validation
- `app/practice-data.ts`: the practice-day shape and the period length
- `app/user-name.ts`: name normalization and the window title

iPhone, in `ios/`:

- `PracticeKit/`: Swift port of the parser, the period formulas and the
  heatmap grid, shared by the app and the widget
- `App/`: setup and the dashboard
- `Widget/`: the widget, its refresh timeline and its sizes
- `Shared/`: colors and the heatmap view, used by both

The renderer is sandboxed with Node integration disabled. Google Sheets requests
run in the Electron main process, and the renderer cannot access the filesystem
or arbitrary Electron APIs.

Contributor notes, including the exact period formulas and the invariants the
code relies on, are in [AGENTS.md](AGENTS.md).
