# Feedback: User Feedback Collection App (Flutter)

A Flutter app that turns an Android phone into a **feedback kiosk owned by one person**.

- The device owner signs in with Google.
- People then hand the phone around and submit bug reports: their contact details, a description of the issue, and screenshots or videos.
- Every report is stored in a local SQLite database, and attachments are saved to the phone's **Downloads** folder.
- Behind a fingerprint / screen-lock check, the owner can browse everything on a dashboard or export it all as a **CSV**.

Built with **BLoC**, **sqflite**, **get_it**, **Firebase Auth + Google Sign-In**, **local_auth**, and a small native **MediaStore** channel for scoped storage.

> Design choices, challenges faced and future improvements are written up in **[docs/DESIGN.md](docs/DESIGN.md)**.

---

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/1_login.png" width="200"/><br/><b>1 · Google login</b></td>
    <td align="center"><img src="docs/screenshots/2_user_details.png" width="200"/><br/><b>2 · User details</b></td>
    <td align="center"><img src="docs/screenshots/3_bug_description.png" width="200"/><br/><b>3 · Bug description</b></td>
    <td align="center"><img src="docs/screenshots/4_media.png" width="200"/><br/><b>4 · Media collection</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/5_thank_you.png" width="200"/><br/><b>5 · Thank you</b></td>
    <td align="center"><img src="docs/screenshots/8_dashboard_locked.png" width="200"/><br/><b>Dashboard: biometric lock</b></td>
    <td align="center"><img src="docs/screenshots/6_dashboard.png" width="200"/><br/><b>Dashboard: overview</b></td>
    <td align="center"><img src="docs/screenshots/7_detail.png" width="200"/><br/><b>Report detail</b></td>
  </tr>
</table>

*The screenshots are rendered from the real widgets with sample data (see [Regenerating screenshots](#regenerating-screenshots)).*

---

## Contents

- [How it works](#how-it-works)
- [Features](#features)
- [App flow](#app-flow)
- [Architecture](#architecture)
- [Data model](#data-model)
- [Device-owner rule](#device-owner-rule)
- [Storage and CSV export](#storage-and-csv-export)
- [Security and privacy](#security-and-privacy)
- [Design system](#design-system)
- [Tech stack](#tech-stack)
- [Getting started](#getting-started)
- [Testing](#testing)
- [Project structure](#project-structure)
- [Troubleshooting](#troubleshooting)
- [Credits](#credits)

---

## How it works

1. **The owner signs in once with Google.** The first Google account that signs in on the device becomes its **owner**. Any other account that tries later is rejected and signed out.
2. **The phone becomes a kiosk.** Each person fills in a three-step form: who they are, what went wrong, and optional photos or videos. Then they submit.
3. **A Thank You screen** confirms the submission, then returns to the start with an empty form after 4 seconds, ready for the next person.
4. **The owner reviews and exports.** Owner-only tools sit behind the grid icon and the avatar on the first form screen:
   - a **dashboard** with stats, charts, search, report details and delete
   - **CSV export** to `Download/Feedback/Exports`

   Both ask for a fingerprint, PIN or password first.

---

## Features

### Assignment requirements

| Requirement | How it's implemented |
|---|---|
| **Clean, professional, animated UI** (Mobbin-inspired) | White, solid-colour design system ([below](#design-system)). It uses the Plus Jakarta Sans typeface, bento layouts, soft layered shadows, press-to-scale buttons with haptics, staggered entrance animations, custom page transitions, count-up numbers and an animated trend chart. |
| **Google Sign-In with Firebase Authentication** | `google_sign_in` 7.x (`GoogleSignIn.instance.authenticate()`) → `GoogleAuthProvider.credential(idToken)` → `FirebaseAuth.signInWithCredential` |
| **Only the device owner can use the app** | The owner is stored in SQLite. Other accounts are rejected and signed out, and the session is restored on relaunch only for the owner. See [Device-owner rule](#device-owner-rule). |
| **BLoC architecture (`flutter_bloc`)** | Four event-driven BLoCs: `AuthBloc`, `FeedbackFormBloc`, `ExportBloc`, `DashboardBloc`. Form values, validation, attachments, navigation signals, export and dashboard state all live in BLoC state. |
| **Local SQL database** | `sqflite` with 4 normalised tables, foreign keys, cascade deletes and transactional writes |
| **Dedicated database service layer** | `DatabaseService` is the **only** class that contains SQL. Repositories add the business rules on top. |
| **Dependency injection** | `get_it`: services and repositories are lazy singletons, BLoCs are factories. Every platform service sits behind an interface, so it can be mocked in tests. |
| **Scoped storage (Downloads via MediaStore)** | A native Kotlin `MethodChannel` writes to `MediaStore.Downloads` (Android 10+, no storage permission needed), with a legacy fallback for Android 7–9 |
| **Five screens in the given order** | Google Login → User Details → Bug Description → Media Collection → Thank You (auto-returns to User Details) |
| **CSV export with the exact columns** | `Device Owner`, `User Details`, `Bug/Issue`, `User Device`, `Description and Media Links`, properly escaped and written with a UTF-8 BOM so Excel reads it correctly |
| **Biometric authentication before export** | `local_auth`: fingerprint or face, with PIN, pattern or password as fallback |

### Extras beyond the brief

- **Owner dashboard:**
  - a hero card with the total and a 14-day bar chart
  - stat tiles: high & critical, last 7 days, with media
  - a severity breakdown whose legend chips act as filters
  - category bars, also tappable filters
  - free-text search
  - reports grouped as Today / Yesterday / This week / Earlier
- **Report detail:** reporter card (tap the email or phone to copy it), description, device, and attachment **thumbnails** that open in the system viewer.
- **Delete a report:** removes the database rows *and* the files the app wrote to Downloads.
- **Biometric gate on the dashboard too**, so a reporter holding the phone can't browse earlier submissions.
- **Graceful when Firebase isn't configured:** the app still builds and runs, and the login screen explains what's missing.
- **Device info captured automatically** for each report, e.g. `Google Pixel 8 · Android 15 (SDK 35)`.
- **Validation with friendly messages:** errors only appear after the first "Continue", there's a live "2 of 3 fields complete" hint and a character counter.
- **Attachment limits:** up to 10 files, 100 MB each, duplicates ignored.

---

## App flow

```mermaid
flowchart LR
    A([Launch]) --> B{Signed in<br/>as owner?}
    B -- no --> L[1 · Google Login]
    L -->|first account ever| O[(Register as<br/>device owner)]
    L -->|different account| R[Rejected +<br/>signed out]
    R --> L
    O --> U
    B -- yes --> U[2 · User Details]
    U -->|Continue| D[3 · Bug Description]
    D -->|Continue| M[4 · Media Collection]
    M -->|Submit| T[5 · Thank You]
    T -->|after 4 s, form cleared| U
    U -. grid icon .-> G{Biometric}
    G --> DB[Dashboard] --> DT[Report detail]
    U -. avatar .-> S[Owner sheet]
    S --> X{Biometric} --> CSV[(CSV in<br/>Downloads)]
```

---

## Architecture

```mermaid
flowchart TB
    subgraph UI[UI layer · lib/ui]
        SCR[Screens & widgets]
    end
    subgraph BLOC[State · lib/blocs]
        AB[AuthBloc]
        FB[FeedbackFormBloc]
        EB[ExportBloc]
        DBB[DashboardBloc]
    end
    subgraph DATA[Data · lib/data]
        OR[OwnerRepository]
        FR[FeedbackRepository]
        DS[DatabaseService<br/>all SQL lives here]
    end
    subgraph SVC[Services · lib/services]
        AS[AuthService<br/>Firebase + Google]
        BS[BiometricService<br/>local_auth]
        MS[MediaStoreService<br/>Kotlin channel]
        PS[MediaPickerService]
        DI2[DeviceInfoService]
        CS[CsvExportService]
    end
    SCR -- events --> BLOC
    BLOC -- states --> SCR
    AB --> AS & OR
    FB --> PS & FR
    EB --> FR & BS & CS
    DBB --> FR & BS & MS
    OR --> DS
    FR --> DS & MS & DI2
    CS --> MS
    GI[[get_it container]] -. provides .-> BLOC & DATA & SVC
```

### BLoCs

| BLoC | Main events | What its state holds |
|---|---|---|
| `AuthBloc` | `AuthStarted`, `AuthGoogleSignInRequested`, `AuthSignOutRequested` | status (initial / unauthenticated / signingIn / authenticated), the owner, a masked owner hint for the login screen, errors, whether Firebase is available |
| `FeedbackFormBloc` | `Reporter*Changed`, `UserDetailsSubmitted`, `Bug*Changed`, `BugDetailsSubmitted`, `MediaPickRequested`, `MediaRemoved`, `FeedbackSubmitted`, `FeedbackFormReset` | every field across screens 2–4, when to reveal errors, the attachment list, picker status, submit status, and a one-shot "advance" signal that drives navigation |
| `ExportBloc` | `ExportOverviewRequested`, `ExportRequested`, `ExportOpenRequested` | entry count, export status (authenticating → exporting → success/failure), the last exported file |
| `DashboardBloc` | `DashboardOpened` (biometric unlock), `DashboardRefreshed`, `DashboardQueryChanged`, `Dashboard*FilterChanged`, `DashboardEntryDeleted`, `DashboardMediaOpened` | lock status, entries (newest first), computed stats including the 14-day series, search and filters, delete signal |

**Navigation is driven by state.** "Continue" dispatches an event. If the step is valid, the BLoC emits an `advanceTick`, and a `BlocListener` pushes the next route. Widgets never decide validity themselves.

**Text fields mirror BLoC state** through a small `SyncedTextField`. It writes to the BLoC on every keystroke. External changes, such as the reset after Thank You, flow back into the field only while it isn't focused, so the BLoC never fights the user's typing.

---

## Data model

```mermaid
erDiagram
    device_owner ||--o{ feedback : collects
    reporters ||--o{ feedback : submits
    feedback ||--o{ feedback_media : has

    device_owner {
        TEXT uid PK
        TEXT email
        TEXT display_name
        TEXT photo_url
        INTEGER registered_at
    }
    reporters {
        INTEGER id PK
        TEXT name
        TEXT email UK "case-insensitive"
        TEXT phone
        INTEGER updated_at
    }
    feedback {
        TEXT id PK "uuid"
        TEXT owner_uid FK
        INTEGER reporter_id FK
        TEXT title
        TEXT category
        TEXT severity
        TEXT description
        TEXT device_info
        INTEGER created_at
    }
    feedback_media {
        INTEGER id PK
        TEXT feedback_id FK "ON DELETE CASCADE"
        TEXT file_name
        TEXT mime_type
        TEXT kind "image or video"
        TEXT uri "content:// from MediaStore"
        TEXT public_path "Download/Feedback/Media/…"
    }
```

- **Reporters are upserted by email**, so the same person submitting twice doesn't create duplicate rows.
- **Each report is written in a single transaction:** the reporter upsert, the feedback row and its media rows.
- **Deleting a report** cascades to its media rows and removes reporters that no longer have any reports.

---

## Device-owner rule

- **First sign-in claims the device.** The first Google account to sign in is stored in `device_owner`. The insert happens inside a transaction, so two accounts can never both claim the device.
- **Other accounts are turned away.** A later sign-in with a different account is rejected and immediately signed out. The login screen shows which (masked) account owns the device, e.g. `Registered to ja•••@gmail.com`.
- **Sign-out keeps the owner.** Signing out does **not** clear the owner record, so only that account can come back in.
- **Relaunch checks the owner.** On launch, a cached Firebase session is accepted only if it still belongs to the owner.
- **Profile changes are synced.** If the owner's Google name or photo changes, the stored owner is updated.

---

## Storage and CSV export

### Where files go

| What | Location on the device |
|---|---|
| Attachments (copied when a report is submitted) | `Download/Feedback/Media/feedback_<timestamp>_<id>_<n>.<ext>` |
| CSV exports | `Download/Feedback/Exports/feedback_export_<timestamp>.csv` |
| Database | app-private `databases/feedback.db` |

### Scoped storage

`android/app/src/main/kotlin/…/MediaStoreChannel.kt` exposes `saveToDownloads`, `openUri`, `thumbnail` and `deleteUri`.

| Android version | How the file is written |
|---|---|
| **10+ (API 29+)** | Inserted into `MediaStore.Downloads` with `RELATIVE_PATH` and the `IS_PENDING` write pattern. **No storage permission needed.** The final display name is read back, in case MediaStore renamed it to avoid a collision. |
| **7–9 (API 24–28)** | Written to the public Downloads folder after a runtime `WRITE_EXTERNAL_STORAGE` request (declared with `maxSdkVersion="28"`), then media-scanned. |

Thumbnails come from `ContentResolver.loadThumbnail` on API 29+, or from `MediaMetadataRetriever` / sampled bitmap decoding on older versions.

### CSV format

The five columns match the brief exactly:

| Device Owner | User Details | Bug/Issue | User Device | Description and Media Links |
|---|---|---|---|---|
| `Owner Name <owner@gmail.com>` | `Name: …` / `Email: …` / `Phone: …` | `[Critical] Crash: App crashes when tapping Pay` + reported time | `Google Pixel 8 · Android 15 (SDK 35)` | the description, then one line per attachment: `- Download/Feedback/Media/x.jpg (content://…)` |

- Multi-line cells, commas and quotes are escaped by the `csv` package.
- The file starts with a UTF-8 BOM so Excel shows non-ASCII names correctly.
- After exporting, **Open** launches the CSV in any installed viewer.

---

## Security and privacy

- **Biometric gate:** CSV export and the dashboard both require fingerprint, face or the device PIN / pattern / password. Devices without a screen lock get a clear message instead of a crash.
- **No accidental sharing:** reporters' details never leave the device unless the owner exports them.
- **No credentials in the repo:** `google-services.json`, `GoogleService-Info.plist`, keystores and `local.properties` are git-ignored.
- **Clean-up on delete:** deleting a report also removes its files from Downloads.

---

## Design system

The design takes its cues from **[Mobbin](https://mobbin.com/)**: a white canvas, black ink, black pill buttons, and big, tightly tracked headlines. It uses **solid colours only, with no gradients**.

| Token | Value | Used for |
|---|---|---|
| Canvas / Page | `#FFFFFF` / `#F6F6F8` | screens / the grey page that dashboard cards sit on |
| Ink | `#0B0B0F` | text, primary buttons, the dashboard hero card |
| Lavender | `#EEEAFF` / `#5B3FD9` | reporters, the UI category, the owner |
| Sky | `#E2F0FF` / `#1A6FD1` | performance, last 7 days |
| Mint | `#DBF6E8` / `#0F8A4F` | low severity, success, media |
| Lemon | `#FFF3C4` / `#9A6E00` | medium severity, today in the trend chart |
| Peach | `#FFEADB` / `#D2581A` | high severity |
| Rose | `#FFE3E8` / `#D1233F` | critical severity, crashes, delete |

- **Typography:** Plus Jakarta Sans (bundled), with ExtraBold headlines at −1 to −1.6 letter-spacing.
- **Depth:** cards use two layered low-opacity shadows instead of borders.
- **Motion:** `flutter_animate` handles staggered fade/slide entrances. Page transitions are a custom shared-axis-style fade and slide, numbers count up, bars grow, and the success screen has a check-mark burst.
- **Touch:** tappable surfaces scale down slightly when pressed and give a selection haptic; submitting gives a medium impact. Primary actions are pinned above the keyboard.

---

## Tech stack

| Area | Packages |
|---|---|
| State management | `flutter_bloc` ^9.1, `equatable` ^3.0 |
| Dependency injection | `get_it` ^9.3 |
| Database | `sqflite` ^2.4, `path` |
| Auth | `firebase_core` ^5.2, `firebase_auth` ^7.1, `google_sign_in` ^7.2 |
| Biometrics | `local_auth` ^3.0 |
| Media | `image_picker` ^1.2, native MediaStore channel (Kotlin) |
| Export | `csv` ^8.0, `path_provider` |
| Misc | `device_info_plus`, `intl`, `uuid`, `flutter_animate` |
| Testing | `flutter_test`, `bloc_test`, `mocktail`, `sqflite_common_ffi` |

Requires Flutter **3.47+** / Dart **3.13+**. Android `minSdk` is **24**.

---

## Getting started

### Prerequisites

- Flutter 3.47+ (`flutter --version`)
- An Android device or emulator with **Google Play services**, Android 7.0+ (API 24)
- A **screen lock** (fingerprint, PIN or password) set on the device, for export and the dashboard

### 1. Clone and install

```bash
git clone https://github.com/Adityaraj-B/Feedback.git
cd Feedback
flutter pub get
```

### 2. Configure Firebase (needed for Google Sign-In)

The repository does **not** include Firebase credentials. Without them the app still builds and runs, but the login screen says Firebase isn't configured.

1. Create a project in the [Firebase console](https://console.firebase.google.com).
2. **Add an Android app** with package name **`com.feedbackcollector.app`**.
3. Add your **SHA-1** (and SHA-256) signing fingerprints. Google Sign-In won't work without them.
   ```bash
   cd android && ./gradlew signingReport
   ```
   or
   ```bash
   keytool -list -v -alias androiddebugkey -keystore ~/.android/debug.keystore -storepass android
   ```
4. In **Authentication → Sign-in method**, enable **Google**.
5. Download **`google-services.json`** and put it at `android/app/google-services.json`.
   The Google Services Gradle plugin is applied automatically once that file exists. You don't need to add the Firebase BoM or other Gradle dependencies by hand; the FlutterFire plugins bring them.
6. *(iOS, optional)* add `GoogleService-Info.plist` to `ios/Runner`, and replace `REPLACE_WITH_REVERSED_CLIENT_ID` in `ios/Runner/Info.plist`.

### 3. Run

```bash
flutter run
```

The first Google account you sign in with becomes the device owner.

### 4. Build an APK

```bash
flutter build apk --release
```

The release build is signed with the debug key by default. Add your release SHA-1 to Firebase as well, or Google Sign-In will fail on release builds.

---

## Testing

```bash
flutter analyze
flutter test
```

There are **29 tests**:

| File | What it covers |
|---|---|
| `test/csv_and_validators_test.dart` | CSV column order, round-trip escaping of commas, quotes and newlines, "Media: none"; email, phone and description validators; email masking |
| `test/database_and_repository_test.dart` | real SQLite (`sqflite_common_ffi`, in-memory): first account claims ownership, others are denied, profile sync, transactional insert, reporter upsert, media links, delete with file clean-up |
| `test/blocs_test.dart` | `AuthBloc` (owner rejection and sign-out, success, missing Firebase), `FeedbackFormBloc` (validation, advancing, media cap, submit + reset), `ExportBloc` (biometric failure blocks export, success, empty DB) |
| `test/dashboard_test.dart` | `DashboardBloc` (locked without biometrics, stats, filters, delete) plus a widget walk-through: unlock → stats → search → detail → delete |
| `test/screens_test.dart` | widget tests: login renders the right state; the full five-screen flow, including validation errors and the auto-redirect with a cleared form; owner-sheet export (success and biometric failure) |

### Regenerating screenshots

The images in `docs/screenshots` are rendered headlessly from the real widgets, using sample data and the bundled fonts:

```bash
flutter test tool/screenshots/capture_test.dart --update-goldens
```

---

## Project structure

```
lib/
├── main.dart                          # Firebase init (tolerates missing config) → DI → runApp
├── app.dart                           # BLoC providers, theme, AuthGate (splash / login / user details)
├── core/
│   ├── di/injection.dart              # get_it registrations
│   ├── theme/app_theme.dart           # colour tokens, tiles, shadows, typography, component themes
│   └── utils/validators.dart          # pure validation rules + email masking
├── data/
│   ├── db/database_service.dart       # all SQL: schema, owner, feedback, media, delete
│   ├── models/models.dart             # AppUser, DeviceOwner, Reporter, FeedbackEntry, media, enums
│   └── repositories/
│       ├── owner_repository.dart      # device-owner rules
│       └── feedback_repository.dart   # submit (copy media → DB), list, count, delete
├── services/
│   ├── auth_service.dart              # Google Sign-In → Firebase Auth
│   ├── biometric_service.dart         # local_auth wrapper with friendly outcomes
│   ├── media_store_service.dart       # Dart side of the MediaStore channel
│   ├── media_picker_service.dart      # gallery / camera photo / camera video
│   ├── device_info_service.dart       # "Pixel 8 · Android 15 (SDK 35)"
│   └── csv_export_service.dart        # CsvBuilder + export to Downloads
├── blocs/
│   ├── auth/auth_bloc.dart
│   ├── feedback_form/feedback_form_bloc.dart
│   ├── export/export_bloc.dart
│   └── dashboard/dashboard_bloc.dart
└── ui/
    ├── screens/                       # login, user details, bug description, media, thank you,
    │                                  # dashboard, report detail
    └── widgets/
        ├── common.dart                # buttons, Pressable, cards, step header, text field, pills…
        └── owner_sheet.dart           # owner tools + export result

android/app/src/main/kotlin/com/feedbackcollector/app/
├── MainActivity.kt                    # FlutterFragmentActivity (required by local_auth)
└── MediaStoreChannel.kt               # save / open / thumbnail / delete in Downloads

assets/fonts/                          # Plus Jakarta Sans (OFL)
docs/
├── DESIGN.md                          # design choices, challenges, future improvements
└── screenshots/                       # images used in this README
test/                                  # unit, BLoC and widget tests
tool/screenshots/capture_test.dart     # screenshot generator
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Login says *"Firebase is not configured"* | Add `android/app/google-services.json` and rebuild ([step 2](#2-configure-firebase-needed-for-google-sign-in)). |
| Google sign-in fails with error **10 / `DEVELOPER_ERROR`** | The SHA-1 registered in Firebase doesn't match the key that signed the APK. Add it, download a fresh `google-services.json`, and rebuild. |
| *"serverClientId required"* | `google-services.json` has no web OAuth client. Enable the Google provider in Firebase Auth, then re-download the file. |
| *"X is not the owner of this device"* | Working as intended: only the first account can sign in. Clear the app's data to reset ownership. |
| *"Set up a screen lock"* on export or the dashboard | The device has no PIN, password or fingerprint. Add one in system settings. |
| Gradle: `Unable to establish loopback connection` (Windows) | Point the JDK's socket temp dir at a path without spaces: `$env:JAVA_TOOL_OPTIONS='-Djdk.net.unixdomain.tmpdir=C:\tmp'` then rebuild. |

---

## Credits

- UI inspiration: [Mobbin](https://mobbin.com/).
- **Plus Jakarta Sans** © 2020 The Plus Jakarta Sans Project Authors, licensed under the SIL Open Font License 1.1 (see [`assets/fonts/OFL.txt`](assets/fonts/OFL.txt)).
