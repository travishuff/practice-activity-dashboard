# Install Practice Activity on your iPhone

The iPhone app and its widget are built and installed from Xcode. They are not
part of the GitHub release. Run the commands below from the repository root.

## 1. One-time Mac setup

1. **Sign Xcode in to your Apple Developer account.** In Xcode, go to
   **Settings → Accounts**, click **+**, choose **Apple ID**, and sign in with
   the account you use for the Mac app's Developer ID.
2. **Find your team ID.** Go to https://developer.apple.com/account and open
   **Membership details**. The team ID is a 10-character code like
   `AB12CD34EF`.
3. **Give the project your team ID:**

   ```bash
   cp ios/Config/Local.xcconfig.example ios/Config/Local.xcconfig
   ```

   Open `ios/Config/Local.xcconfig` and replace `ABCDE12345` with your team
   ID. Git ignores this file.
4. **Generate the Xcode project.** You need
   [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

   ```bash
   pnpm ios:project
   ```

   Run this again whenever `ios/project.yml` or `Local.xcconfig` changes.
   Don't set the team in Xcode's Signing tab instead: regenerating the project
   wipes that out.

## 2. One-time iPhone setup

1. Connect the iPhone to the Mac with a cable, unlock it, and tap **Trust**
   when it asks about the computer.
2. Turn on Developer Mode on the iPhone. Go to
   **Settings → Privacy & Security → Developer Mode**, switch it on, and
   restart when asked. After the restart, confirm by tapping **Turn On**.

   The Developer Mode option only appears once Xcode has seen the phone. If it
   isn't there, do step 3 below first, then come back.

## 3. Build and install

1. Open the project:

   ```bash
   open ios/PracticeActivity.xcodeproj
   ```

2. In the toolbar at the top of Xcode, click the device menu next to
   **PracticeActivity** and pick your iPhone. The first time, Xcode may say it
   needs to download support for your iPhone's iOS version. Let it finish.
3. Press **⌘R** (or the ▶ button). Automatic signing registers the app ID,
   the widget's ID and the shared App Group on your developer account, then
   installs the app.
4. If the iPhone says **Untrusted Developer** when the app opens, go to
   **Settings → General → VPN & Device Management**, tap your developer
   account, and choose **Trust**.

## 4. Connect your Practice Log

You need the Google Sheets link on the phone:

- **From the Mac:** copy the link on the Mac, then tap **Paste** in the app.
  This works if both devices use the same Apple ID with Handoff on.
- **From the iPhone:** in the Google Sheets app, open the sheet, tap
  **Share**, then **Copy link**.

In Practice Activity, tap **Paste**, optionally enter your name, then tap
**Connect Practice Log**. The dashboard should show the same numbers as the
desktop app.

## 5. Add the widgets

- **Home Screen:** touch and hold an empty spot until the icons jiggle. Tap
  **Edit** (top-left), then **Add Widget**, search for **Practice**, swipe to
  the size you want, and tap **Add Widget**. Tap **Done**.
- **Lock Screen:** touch and hold the Lock Screen, tap **Customize**, choose
  **Lock Screen**, tap the widget area, and pick **Practice**.

## Things to know

- **Install lifetime:** an install built from Xcode with a paid account lasts
  about a year. When it expires, the app won't open; connect the phone and
  press ⌘R again to renew. Your settings are kept.
- **Updating after code changes:** pull, run `pnpm ios:project`, and press ⌘R
  with the phone connected. After the first install, the phone can also show
  up in Xcode over Wi-Fi.
- **If signing fails with "bundle identifier is not available":** another
  developer has already registered `com.practiceactivity.ios`. Change
  `bundleIdPrefix` and the two `PRODUCT_BUNDLE_IDENTIFIER` values in
  `project.yml`, and the App Group in `project.yml` and
  `PracticeKit/Sources/PracticeKit/PracticeStore.swift`, to a prefix of your
  own, then run `pnpm ios:project` again.
- **Go to Practice Log:** install the Google Sheets app to have the sheet open
  at your latest logged day. Without it, the link opens in Safari, which shows
  the top of the sheet.
- **Widget freshness:** iOS decides when the widget refreshes. Open the app or
  pull down to refresh, and the widget updates right away.
