# Privacy Policy — Kamus Bahasa Kutai

Last updated: 11 December 2026
Effective date: 11 December 2026

Kamus Bahasa Kutai ("the App", package `id.kdp.kamuskutai`) is published by Kukar Digital Pioneers.

Canonical URL (for Google Play Console): https://ehanbib27.github.io/KK/privacy/

## Summary

The App is an offline Kutai–Indonesian dictionary. It has **no accounts, no backend server,
no analytics, no advertising, no tracking, and no network access** (`INTERNET` permission is
not requested). Everything you enter in the App stays on your own device.

## Data the App handles — and where it goes

All of the following is stored **only on your device** (Android app-private storage via
`shared_preferences`) and is never transmitted to us or to any third party:

| Data | How it is used | Leaves the device? |
|---|---|---|
| Display name you type in Profile | Shown in the App header/avatar area | No |
| Profile photo you pick from your gallery (resized to max 1024×1024, JPEG quality 88%) | Shown as your profile avatar | No |
| Dictionary files (`.parquet`) you pick yourself | Replaces the built-in word list on your device | No |
| Favorites, search history, recently viewed words | Powers the Favorites/History screens | No |
| Word suggestions you submit in the App | Listed in your local "Usulan" management screen | No — not sent anywhere |
| Theme (light/dark) and other preferences | Restores your settings | No |

Because the data never leaves your device:

- We do **not** collect, sell, share, or disclose any personal data.
- There is **no advertising ID**, no analytics SDK, and no third-party SDK that collects data.
- The App's Google Play **Data Safety** answers are therefore: *No data collected* and
  *No data shared*.

## Permissions

The release build requests **no dangerous permissions**. The only entry is an
auto-generated signature-level permission (`DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`)
that Android adds for internal broadcast protection; it is not used to access your data.

When you tap "pick photo" or "pick dictionary file", the App opens the system photo/file
picker. Android's picker lets you choose a single item; the App reads only the item you
selected and does not scan your photo library or files. No `READ_MEDIA_*`,
`READ_EXTERNAL_STORAGE`, or camera permission is requested.

## Children

The App is a general dictionary for learners, speakers, and researchers. It contains no
accounts, chat, purchases, or advertising, and does not knowingly collect data from anyone.

## Your control

- You can change or clear your display name and profile photo at any time in the Profile screen.
- You can clear history and favorites in the App.
- Uninstalling the App permanently deletes all locally stored App data.
- The JSON archive backup feature copies your on-device data to the clipboard only when
  **you** tap it; the App does not send it anywhere.

## Changes to this policy

If the App ever gains network features, accounts, or analytics, this policy will be
updated and its date revised **before** such a version is released, and the Play Data
Safety form will be updated to match.

## Contact

Questions about this policy: Kukar Digital Pioneers, Tenggarong, Kalimantan Timur, Indonesia.
Please use the support email listed on the App's Google Play page.
Source of truth in this repo: `PRIVACY_POLICY.md` (the HTML page under `docs/privacy/` is generated from it).
