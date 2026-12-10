# Design Notes — Feedback App

## 1. Design choices

### Visual design
- **Inspiration (Mobbin patterns):** onboarding screens with a gradient hero and floating preview cards, a "Step X of 3" header with a progress bar for multi-step forms, filled rounded inputs with quiet borders, chip selectors, and a celebratory confirmation screen.
- **White palette with solid colours, following Mobbin's own look:** a white canvas, black ink, black pill primary buttons, light-grey pill secondaries, and heavy, tightly tracked headlines. There are no gradients.
- **Typography:** Plus Jakarta Sans (bundled, OFL), with ExtraBold headlines at -1 to -1.6 letter-spacing for the dense, editorial feel of current product sites, and SemiBold for input text.
- **Depth without borders:** cards sit on a very light grey page (`#F6F6F8`) with two layered low-opacity shadows, a 1 px contact shadow plus a wide soft one. Primary buttons get a lifted shadow.
- **Bento layouts:** the login hero and the dashboard use mixed-size solid tiles. The dashboard leads with a black hero card holding the total, a "+N this week" chip and a 14-day bar chart where today is highlighted.
- **Tactile, native-feeling interactions:** every tappable surface scales down slightly while pressed and fires a selection haptic; submitting fires a medium impact. Primary actions sit in a bar pinned above the keyboard.
- **Colour carries meaning.** Six solid pastel tiles (lavender, sky, mint, peach, rose, lemon), each a background plus a darker matching foreground, are used only for data:
  - severity: low → mint, medium → lemon, high → peach, critical → rose
  - category: each category has its own tile
  - stat cards on the dashboard
- **Motion with a purpose:**
  - staggered fade/slide-in of fields so the eye follows the form top to bottom
  - shared-axis-style page transitions that make the steps feel sequential
  - colour-coded severity tiles with signal-strength bars
  - count-up numbers and growing bars on the dashboard
  - error banners with a short shake
  - an elastic check-mark with a particle burst and countdown bar on the Thank You screen
- **No image assets:** the Google "G" is drawn with a `CustomPainter`, and the hero art uses widgets, which keeps the repo light.

### Architecture

```
UI (screens/widgets)  ──events──▶  BLoC  ──▶  Repository  ──▶  DatabaseService (SQL)
        ▲                           │               └──────▶  Services (MediaStore, DeviceInfo)
        └──────── state ────────────┘
```

- **Four BLoCs, one per concern:**
  - `AuthBloc`: session, ownership, login errors.
  - `FeedbackFormBloc`: every field across screens 2–4, validation, attachments, submission.
  - `ExportBloc`: entry count, biometric gate, export status.
  - `DashboardBloc`: biometric unlock, entries, computed stats, search/filters, delete, opening media.
- **Bloc rather than Cubit:** the brief asks for UI that reacts to events, and named events also make the BLoC tests read like a user script.
- **Navigation is driven by state:**
  - "Continue" dispatches a `...Submitted` event.
  - If the step is valid, the BLoC emits a one-shot `advanceTick`, and a `BlocListener` on the screen pushes the next route.
  - Otherwise the BLoC flips `showErrors`, so errors appear only after the first attempt.
  - Widgets never decide validity themselves.
- **`SyncedTextField`:** each text field mirrors the BLoC value. A reset pushes the empty values back into the controllers, but only while the field is not focused, so the BLoC never fights the user's typing.
- **Data layers:**
  - `DatabaseService` is the only class that contains SQL.
  - `OwnerRepository` holds the ownership rules.
  - `FeedbackRepository` copies media to shared storage, then writes the entry in one transaction.
- **DI with `get_it`:**
  - Services and repositories are lazy singletons, and BLoCs are factories.
  - Every platform dependency (auth, biometrics, MediaStore, picker, device info) sits behind an interface, so tests use mocks or fakes.

### Data model (SQLite)

| Table | Purpose |
|---|---|
| `device_owner` | Single row: the Google account that owns the device |
| `reporters` | Who submitted feedback. Upserted by e-mail (case-insensitive), so repeat reporters aren't duplicated. |
| `feedback` | One row per submission: title, category, severity, description, device info, timestamp, plus foreign keys to owner and reporter |
| `feedback_media` | Attachments: `content://` URI plus a human-readable `Download/Feedback/Media/...` path, with `ON DELETE CASCADE` |

### Device-owner rule
- The first Google account that signs in is stored as the owner. The insert runs inside a transaction, so two accounts can't both claim the device.
- A later sign-in with a different account is rejected and immediately signed out of Firebase. The login screen then shows which (masked) account owns the device.
- Signing out keeps the owner record, so only that account can sign back in.
- On launch, a cached Firebase session is accepted only if it still matches the owner.

### Owner dashboard (beyond the brief)
- **Why it's gated:** the brief describes a collect-and-export kiosk. Reports hold other people's contact details, so the dashboard asks for biometrics every time it opens, the same check as export. That way a reporter holding the phone can't browse earlier submissions.
- **What it shows:**
  - stat tiles: total, last 7 days, high & critical, with media
  - a stacked severity bar whose legend chips double as filters
  - category bars, which are also tappable filters
  - free-text search over title, description and reporter
- **Report detail:**
  - reporter card, where tapping an email or phone number copies it
  - description and device
  - attachment thumbnails, generated natively with `ContentResolver.loadThumbnail` on API 29+, or `MediaMetadataRetriever` / sampled decode on older versions; tapping one opens it in the system viewer
  - delete with confirmation, which removes the DB rows (media rows cascade), any reporters left without reports, and the files the app wrote to Downloads

### Storage & export
- Media and CSVs go to `Download/Feedback/{Media,Exports}` through **MediaStore.Downloads** (scoped storage, API 29+, no permission).
- On API 24–28 the Kotlin channel writes to the public Downloads directory and media-scans the file. This path asks for `WRITE_EXTERNAL_STORAGE` at runtime; the manifest declares it with `maxSdkVersion=28`.
- MediaStore may rename a file on collision, so the channel reads back the final display name.
- **CSV:**
  - Uses the five required columns, encoded with the `csv` package so commas, quotes and newlines in descriptions are escaped.
  - The UTF-8 BOM lets Excel show non-ASCII names correctly.
  - Media links show both a readable path and the `content://` URI.
- **Biometric gate:** `local_auth` with `biometricOnly: false`, so fingerprint/face works and PIN, pattern or password is accepted as fallback. Devices with no screen lock get a clear message instead of a crash.

## 2. Challenges

1. **New plugin APIs:**
   - `google_sign_in` 7.x replaced `signIn()` with `GoogleSignIn.instance.initialize()` / `authenticate()`. On Android it also needs a `serverClientId`, which the plugin reads from the `default_web_client_id` resource generated by the google-services plugin.
   - `local_auth` 3.x moved its options to named parameters and throws `LocalAuthException` codes.
   - Both were implemented from the packages' own sources and examples, not older tutorials.
2. **Building without Firebase credentials.** Credentials can't be committed, so:
   - the Google Services Gradle plugin is applied only when `google-services.json` exists
   - `Firebase.initializeApp()` failures are caught
   - the login screen explains what is missing
   - the project compiles and its tests run on a fresh clone
3. **Scoped storage to Downloads.** No maintained plugin covered both MediaStore.Downloads and the API ≤ 28 fallback, so this is a small Kotlin `MethodChannel`. It uses the `IS_PENDING` write pattern, cleans up on failure, and wires the runtime-permission callback for the legacy path.
4. **`local_auth` needs a `FragmentActivity`**, so `MainActivity` extends `FlutterFragmentActivity`.
5. **Testing animated UI.** Looping `flutter_animate` effects mean `pumpAndSettle` never settles. The widget test pumps explicit frames and unmounts the tree at the end to cancel timers.

## 3. Improvements with more time

- **Editing reports** from the dashboard, plus date-range filters and charts over time.
- **Video thumbnails and in-app preview:** use `video_thumbnail` / `video_player` instead of the generic play tile, and add image annotation (draw or blur over screenshots).
- **Drift instead of raw sqflite:** compile-time-checked queries, reactive streams for live counts, and structured migrations.
- **Encryption at rest:** use SQLCipher for the DB, since reporters' PII is stored locally.
- **Export options:**
  - date-range filters
  - share sheet (`share_plus`)
  - zip bundle of CSV plus media
  - incremental "since last export"
- **Owner management:** a deliberate "transfer ownership / reset device" flow behind biometrics, rather than requiring an app-data wipe.
- **Sync:** optional upload to Firestore or Cloud Storage when online, with offline queueing.
- **Golden tests and integration tests** on a real device (`integration_test`), plus CI (GitHub Actions) running `analyze`, `test` and an APK build.
- **Accessibility pass:** semantics labels on custom controls (severity picker, media tiles), larger text scaling checks, and reduced-motion support (`MediaQuery.disableAnimations`).
- **Localisation** with `flutter_localizations` / ARB files.
- **Partial-save cleanup:** if one of several media copies fails during submit, files already written to `Download/Feedback/Media` stay there and a retry copies them again. Track saved URIs and delete them on failure, or make the copy idempotent.
