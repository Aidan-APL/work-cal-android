<p align="center">
  <img src="docs/images/icon.png" width="96" alt="Work Cal icon">
</p>

<h1 align="center">Work Cal</h1>

<p align="center">
  <b>Your rota, at a glance.</b><br>
  <a href="https://aidan-apl.github.io/work-cal-android/">Website</a> ·
  <a href="https://github.com/Aidan-APL/work-cal-android/releases/latest/download/WorkCal.apk">Download for Android (WorkCal.apk)</a> ·
  <a href="https://github.com/Aidan-APL/work-cal-android/releases/latest/download/WorkCal.ipa">Download for iPhone (WorkCal.ipa)</a>
</p>

<p align="center">
  <img src="docs/images/screen-main.png" width="200" alt="Month view with work days, payday, holidays and bank holidays">
  <img src="docs/images/screen-swap.png" width="200" alt="Swap Rota turned on">
  <img src="docs/images/screen-note.png" width="200" alt="Booking a holiday on a day">
  <img src="docs/images/screen-light.png" width="200" alt="Light mode with purple work days">
</p>
<p align="center"><sub>Month view · Swap Rota · Booking a holiday · Light mode. Screens show example dates and notes.</sub></p>

<h3 align="center">Home-screen widgets</h3>
<p align="center">
  <img src="docs/images/widgets.png" width="620" alt="Work Cal widgets: Today, Payday, Next 7 days, Holidays left and Month">
</p>
<p align="center"><sub>Today · Payday · Holidays left · Next 7 days · Month (tap ‹ › to change month). In dark or light, to match the app.</sub></p>

The Work Cal rota calendar for Android and iPhone.

- **Android** (`app/`): Kotlin and Jetpack Compose.
- **iPhone** (`ios/`): SwiftUI, with WidgetKit for the widgets. Needs iOS 17.6 or later.

Both apps work the same way:

- 2-week rota for KP night shift: Wed, Thu, Fri, (Sat off), Sun, Mon, Tue, then a week off. The rota starts on Wed 4 March 2026.
- **Swap Rota** flips which week you're working.
- UK bank holidays (England & Wales, 2025–2027). They're only marked on work days.
- Payday is marked on the 18th of each month.
- Tap any day to add a note.
- Use the 🏖️ Holiday button to mark a day off; it counts against your holiday allowance you have set up.
- Settings: light or dark mode, number size, cell size and work-day colour.
- Home-screen widgets: Today, Payday, Holidays left, Next 7 days, and Month (with ‹ › arrows to flip between months).
  - Android: long-press your home screen › Widgets › Work Cal.
  - iPhone: long-press your Home Screen › Edit › Add Widget › Work Cal.

## Installing on Android

1. On your phone, open the **Releases** page of this repo and download the latest `WorkCal.apk`.
2. Open the downloaded file. If Android asks, allow your browser or Files app to **Install unknown apps**.
3. If Play Protect warns you about an unknown app, tap **Install anyway**. This happens because the app isn't from the Play Store.

To update, install a newer APK over the top. Your notes are kept.

## Installing on iPhone

Work Cal isn't on the App Store, so you sideload it from a computer.

1. Download the latest [`WorkCal.ipa`](https://github.com/Aidan-APL/work-cal-android/releases/latest/download/WorkCal.ipa).
2. Install it with [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io), signing in with your Apple ID.
3. On the iPhone, go to **Settings › General › VPN & Device Management**, tap your Apple ID and tap **Trust**. You may also need to turn on **Developer Mode** in **Settings › Privacy & Security**.

With a free Apple ID, sideloaded apps stop opening after 7 days until you refresh them. AltStore can do that for you automatically. To update, install a newer IPA the same way with the same Apple ID; your notes are kept.

## How builds work

- **Android:** a push that changes the Android app runs `.github/workflows/build-apk.yml`. It builds a signed release APK and publishes it as a new GitHub Release, bringing the latest `WorkCal.ipa` along with it.
- **iPhone:** a push that changes `ios/` runs `.github/workflows/build-ipa.yml` on a GitHub Mac. It builds `WorkCal.ipa` and adds it to the latest release. The IPA isn't signed for anyone in particular; Sideloadly or AltStore sign it with your own Apple ID when you install it.

Changes to the website (`docs/`) or this README don't start a build.



## Building locally

- **Android:** open the folder in Android Studio, then choose **Build > Build App Bundle(s) / APK(s) > Build APK(s)**.
- **iPhone:** open `ios/Work Cal.xcodeproj` in Xcode 26 or later, choose your team under **Signing & Capabilities** for both targets, and run it on your phone.
