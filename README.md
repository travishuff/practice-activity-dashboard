# Practice Activity

[![CI](https://github.com/travishuff/practice-activity-dashboard/actions/workflows/ci.yml/badge.svg)](https://github.com/travishuff/practice-activity-dashboard/actions/workflows/ci.yml)

## Download the installer

[**Download Practice Activity v1.2.0 for macOS (.dmg) →**](https://github.com/travishuff/practice-activity-dashboard/releases/download/v1.2.0/Practice-Activity-v1.2.0-macOS-universal.dmg)

[**Download Practice Activity v1.2.0 for Windows (.exe) →**](https://github.com/travishuff/practice-activity-dashboard/releases/download/v1.2.0/Practice-Activity-v1.2.0-Windows-x64-Setup.exe)

The macOS installer works on both Apple Silicon and Intel Macs. The Windows
installer works on 64-bit PCs. You can also
[view all releases](https://github.com/travishuff/practice-activity-dashboard/releases).

Practice Activity is a desktop dashboard for the Mark Walker Practice Log.
It reads the existing Google Sheets layout and displays a 365-day practice
heatmap and summary that you refresh on demand.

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

## Install on Windows

The release artifact is a 64-bit Windows Setup executable. This development
build is unsigned, so Microsoft Defender SmartScreen may show a warning the
first time it is opened.

1. Open the
   [GitHub Releases page](https://github.com/travishuff/practice-activity-dashboard/releases)
   and download `Practice-Activity-v<version>-Windows-x64-Setup.exe`.
2. Open the downloaded Setup executable.
3. If Microsoft Defender SmartScreen says it prevented an unrecognized app
   from starting:

   - Click **More info**.
   - Confirm the publisher is **Unknown publisher** and that you downloaded the
     installer from this repository.
   - Click **Run anyway**.

4. Wait for installation to finish. Practice Activity should open
   automatically; if it does not, open it from the **Start** menu.
5. Follow the first-run instructions to **share and connect the Practice Log**.

The installed app includes its own runtime. End users do not need Node.js,
pnpm, PowerShell, or this source repository.

## Updates

Practice Activity keeps itself up to date. It checks for a new version shortly
after it opens and about once a day after that, and downloads it in the
background. When the download finishes, an **Update to v…** button appears at
the top of the dashboard. Click it to see what changed, then choose
**Restart Now**, or **Later** to have the update installed the next time you
open the app.

To check right away, choose **Check for Updates…** from the **Practice
Activity** menu on macOS or the **Help** menu on Windows. Turn off **Check for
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
more days and up to 8 hours per day, and it shows the average hours per day you
would reach, starting from the same Average shown above.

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

The first three run in CI on every push to `main` and every pull request,
against Node 22 and Node 24. Installer packaging runs in the release workflow
when a version tag is pushed.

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

Windows installers are not yet signed; SmartScreen may still warn on first run.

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

### Windows

Build an unsigned 64-bit Setup executable on Windows:

```bash
pnpm make:win
```

Squirrel writes the installer and its supporting package files under
`out/make/squirrel.windows/x64/`.

## Release versioning

Every published version includes a macOS DMG and a 64-bit Windows Setup
executable. Releases use [Semantic Versioning](https://semver.org/) from
`package.json` and matching Git tags such as `v1.2.0`:

- patch (`0.1.1`) for fixes that do not change expected behavior
- minor (`0.2.0`) for new backward-compatible features
- major (`1.0.0`) for incompatible changes; `1.0.0` also marks the first stable release

To release, add one of the labels `release: patch`, `release: minor` or
`release: major` to a pull request before merging it. On merge,
[`release-label.yml`](.github/workflows/release-label.yml) runs
[`scripts/bump-version.mjs`](scripts/bump-version.mjs), which updates the
version in `package.json`, `app/version.ts` and the README download links. It
then commits the bump to `main`, tags it, and starts the release workflow.
Pull requests without a release label release nothing.

To release by hand instead, set the version in those three files, commit, and
push the matching tag:

```bash
git tag v<version>
git push origin v<version>
```

The release workflow builds on native macOS and Windows runners, creates the
GitHub Release, and uploads both installers plus their SHA-256 checksum files.
It rejects a tag that does not match the version in `package.json`. Before a
Windows installer can be uploaded, the workflow installs it silently, launches
the installed dashboard, verifies that first-time setup renders, uninstalls the
app, and checks that its registration and shortcuts were removed.

To prepare the same versioned artifacts locally, use `pnpm release:mac` on
macOS or `pnpm release:win` on Windows. They are written under
`out/release/v<version>/`; everything under `out/` is generated and is not
committed to Git.

Each release also carries the files the in-app updater downloads: a
`-darwin-universal.zip` of the notarized app, and the Windows `RELEASES` file
with its `.nupkg`. Installed copies find them through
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

- `app/practice-sheet.ts`: Google GViz parsing and Practice Log validation
- `app/electron-api.ts`: the typed IPC contract and payload validation
- `app/practice-data.ts`: the practice-day shape and the period length
- `app/user-name.ts`: name normalization and the window title

The renderer is sandboxed with Node integration disabled. Google Sheets requests
run in the Electron main process, and the renderer cannot access the filesystem
or arbitrary Electron APIs.

Contributor notes, including the exact period formulas and the invariants the
code relies on, are in [AGENTS.md](AGENTS.md).
