# Work Cal (Android)

Android version of the Work Cal rota calendar. It's written in Kotlin and Jetpack Compose.

- 2-week rota: Wed, Thu, Fri, (Sat off), Sun, Mon, Tue, then a week off. The rota starts on Wed 4 March 2026.
- **Swap Rota** flips which week you're working.
- UK bank holidays (England & Wales, 2025–2027). They're only marked on work days.
- Payday is marked on the 18th of each month.
- Tap any day to add a note. Use the 🏖️ Holiday button to book a day off; it counts against your holiday allowance.
- Settings: light or dark mode, number size, cell size and work-day colour.

## Installing on Android

1. On your phone, open the **Releases** page of this repo and download the latest `WorkCal-x.y.z.apk`.
2. Open the downloaded file. If Android asks, allow your browser or Files app to **Install unknown apps**.
3. If Play Protect warns you about an unknown app, tap **Install anyway**. This happens because the app isn't from the Play Store.

To update, install a newer APK over the top. Your notes are kept.

## How builds work

Every push to `main` runs `.github/workflows/build-apk.yml`. It builds a signed release APK and publishes it as a new GitHub Release.

Signing uses four repository secrets: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS` and `KEY_PASSWORD`. If they're missing, the build still works but uses a throwaway key. With a throwaway key, each new version has to be uninstalled before the next one installs, which deletes your notes.

## Building locally

Open the folder in Android Studio, then choose **Build > Build App Bundle(s) / APK(s) > Build APK(s)**.
