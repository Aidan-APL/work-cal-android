# Work Cal (Android)

**Website & download:** https://aidan-apl.github.io/work-cal-android/

Android version of the Work Cal rota calendar. It's written in Kotlin and Jetpack Compose.

- 2-week rota for KP night shift: Wed, Thu, Fri, (Sat off), Sun, Mon, Tue, then a week off. The rota starts on Wed 4 March 2026.
- **Swap Rota** flips which week you're working.
- UK bank holidays (England & Wales, 2025–2027). They're only marked on work days.
- Payday is marked on the 18th of each month.
- Tap any day to add a note.
- Use the 🏖️ Holiday button to mark a day off; it counts against your holiday allowance you have set up.
- Settings: light or dark mode, number size, cell size and work-day colour.

## Installing on Android

1. On your phone, open the **Releases** page of this repo and download the latest `WorkCal.apk`.
2. Open the downloaded file. If Android asks, allow your browser or Files app to **Install unknown apps**.
3. If Play Protect warns you about an unknown app, tap **Install anyway**. This happens because the app isn't from the Play Store.

To update, install a newer APK over the top. Your notes are kept.

## How builds work

Every push to `main` runs `.github/workflows/build-apk.yml`. It builds a signed release APK and publishes it as a new GitHub Release.



## Building locally

Open the folder in Android Studio, then choose **Build > Build App Bundle(s) / APK(s) > Build APK(s)**.
