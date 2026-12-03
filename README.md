# PGMate: A Verified PG Finder for Students

> Trust a PG because a phone measured it, not because the listing said so.

PGMate is an Android app (Flutter + Supabase) that helps students find paying-guest (PG) accommodation using **evidence collected on-site by real phones** instead of owner-supplied claims. Photos, Wi-Fi speed, noise levels and deposit refund experiences are all verified by location and by the database.

Built for the Mobile Application Development course (CS4330) at RV University, Bengaluru.

<!-- Add 3-4 screenshots in docs/screenshots/ and uncomment:
<p align="center">
  <img src="docs/screenshots/truth-meter.png" width="22%" />
  <img src="docs/screenshots/search.png" width="22%" />
  <img src="docs/screenshots/map.png" width="22%" />
  <img src="docs/screenshots/blocked-408m.png" width="22%" />
</p>
-->

## The problem

Students choose a PG, usually for a full year, from a few owner-uploaded photos and a description. Photos can be old or borrowed, "high-speed Wi-Fi" is never measured, and nobody records whether previous tenants got their deposit back. PGMate turns each of those claims into something that can be checked.

## Key features

| Feature | How it works |
|---|---|
| **Live photos** | Taken only with the in-app camera (no gallery picker), only within 100 m of the PG, with the GPS fix stored |
| **PG Truth Meter** | Wi-Fi speed (median of three 5 MB downloads) and noise level (15-second dB reading) measured on-site, shown next to the owner's claims. Values are the average of the latest 20 tests |
| **Deposit Refund Score** | Anonymous reports from tenants whose visit is marked "moved in". Shows average % returned, average refund time and tenants still waiting. Owners can reply publicly |
| **Verified n/4 badge** | Counts how many of the four trust signals (photos, Wi-Fi tests, noise tests, deposit reports) a PG has |
| **Search and discovery** | Filters (rent, sharing, gender, food, verified only), four sort orders, distance from the student's college, fair-price indicator per locality, OpenStreetMap view with price pins, favourites |
| **Visit lifecycle** | Request, accept or decline, visited, moved in. Chat opens once a visit is accepted |
| **Real time** | Listings, evidence, visit status, chat and notifications update live through Supabase Realtime |
| **Two roles, one app** | Student or PG Owner, chosen once at sign-up and locked afterwards |

## Anti-fake design

Every piece of evidence is checked twice.

| Check | On the phone | On the server |
|---|---|---|
| Mock / fake GPS | Blocked | n/a |
| GPS accuracy | Must be 50 m or better | Re-checked in the `stamp_evidence` trigger |
| Distance from PG | Must be 100 m or less | Recomputed by the trigger from the PG's stored coordinates |
| Who may submit | Buttons shown only when allowed | Row Level Security (`can_verify_pg`: owner, or a student with an accepted, visited or moved-in visit) |
| Deposit reports | Form only for moved-in tenants | RLS requires a `moved_in` visit |
| Score columns | Never computed on the client | Written only by the `refresh_pg_stats` trigger |

Because these rules live in PostgreSQL, a modified client is rejected too. In testing, a Wi-Fi test attempted from 408 m away was blocked.

## Architecture

```
Screens (lib/features, lib/widgets)
   -> Riverpod providers (lib/core/providers.dart, go_router)
      -> Repositories (lib/data) + device services (lib/services)
         -> Supabase: Auth, PostgreSQL (RLS + triggers), Storage, Realtime
```

External services (no API key needed): Cloudflare speed-test endpoint (Wi-Fi test) and OpenStreetMap tiles (maps).

## Tech stack

| Layer | Technology |
|---|---|
| UI | Flutter (Material 3), Dart |
| State and navigation | flutter_riverpod, go_router |
| Backend | Supabase (Auth, PostgreSQL, Storage, Realtime) |
| Device sensors | geolocator, camera, noise_meter, connectivity_plus, permission_handler |
| Maps | flutter_map, latlong2, OpenStreetMap |

## Project structure

```
lib/
  main.dart            app start, Supabase init
  core/                config, router, providers, theme, errors, utils
  models/              one Dart class per table
  data/                repositories (the only code that talks to Supabase)
  services/            location, Wi-Fi speed, noise services
  features/            auth, home, student, owner, pg_detail, live_camera,
                       truth_meter, deposit, chat, notifications, profile
  widgets/             PgCard, VisitCard, OnSiteStatus, NotificationBell
supabase/
  schema.sql           tables, RLS, triggers, storage bucket, realtime, seed data
  reset.sql            wipes the database so schema.sql can be re-run
test/unit_test.dart    unit tests for the pure logic
android/               Android build configuration
```

The database schema defines 12 tables. See `supabase/schema.sql` for the full definition.

## Getting started

### Prerequisites

- Flutter SDK 3.44 or newer
- Android Studio with the Flutter and Dart plugins, and Android SDK 36
- JDK 17 (bundled with Android Studio)
- An Android device (Android 7.0+). A real phone is recommended because GPS, camera and microphone are central to the app
- A free [Supabase](https://supabase.com) account

Run `flutter doctor` and fix anything marked with an X under *Android toolchain*.

### 1. Set up Supabase (about 10 minutes)

1. Create a new Supabase project (Mumbai, `ap-south-1`, if you are in India).
2. Open **SQL Editor**, paste the whole of `supabase/schema.sql` and run it once on the fresh project. This creates the tables, security rules, triggers, the `pg-photos` storage bucket, realtime, and reference data for localities and colleges around RV University.
3. Go to **Authentication > Sign In / Providers > Email** and turn **off** "Confirm email" so demo accounts do not need an email link.
4. Go to **Project Settings > API Keys** and copy the **Project URL** and the **Publishable key** (`sb_publishable_...`; the legacy `anon` key also works).

> Never put the `service_role` / secret key in the app or in this repository.

### 2. Run the app

Pass your keys at run time (recommended, so nothing is committed):

```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT-ID.supabase.co \
  --dart-define=SUPABASE_KEY=sb_publishable_xxxxxxxx
```

Alternatively, edit the defaults in `lib/core/config.dart`.

To build an installable APK:

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. It is signed with the debug key, which is fine for demos but not for the Play Store.

### Emulator note

Emulators often report mock locations, which the app blocks. For emulator demos only, set `allowMockLocation = true` in `lib/core/config.dart`. Keep it `false` on real devices.

### Checks

```bash
flutter analyze
flutter test        # 18 unit tests
```

## Try it with two phones

| Step | Phone A: Owner | Phone B: Student |
|---|---|---|
| 1 | Sign up, choose **PG Owner**, add a phone number | Sign up, choose **Student**, pick a college |
| 2 | **Add PG** > **Use my GPS** (at the PG) > Publish | PG appears in Search and Map |
| 3 | Open the PG > **Live photo** and **Wi-Fi test** | Photo and measured speed appear live |
| 4 | | **Request a visit** |
| 5 | **Requests > Accept** | "Visit accepted" notification, then **Chat** |
| 6 | | **Verify PG > Noise test** |
| 7 | Mark **Moved in** | Submit a **Deposit report** |
| 8 | **Reply** to the report | Sees the reply |

Security check: walk more than 100 m from the PG and try a photo or test. The app blocks it, and the database rejects it as well.

## Demo accounts

<!-- Fill in after creating them in your own Supabase project, or delete this section. -->
| Role | Email | Password |
|---|---|---|
| Student | `student.demo@example.com` | `change-me` |
| Owner | `owner.demo@example.com` | `change-me` |

## Troubleshooting

| Problem | Fix |
|---|---|
| "Supabase is not configured" screen | Provide the URL and key (see *Run the app*) |
| Stuck on splash / "profile not found" | `schema.sql` was not run before sign-up. Run it, then sign up again |
| "Email not confirmed" | Turn off *Confirm email* in Supabase Auth settings |
| App cannot connect after a week | Free Supabase projects pause after about 7 days of inactivity. Click *Restore* in the dashboard |
| "You are N m away from this PG" | Stand within 100 m of the PG's saved location, or edit the PG and use **Use my GPS** there |
| Wi-Fi test says "not on Wi-Fi" | Connect to Wi-Fi and turn off mobile data |
| Blank map | The phone needs internet access for OpenStreetMap tiles |
| Gradle build fails | `flutter clean && flutter pub get`, and update Android Studio and the SDK |

## Known limitations

- Indoor GPS accuracy varies, so the 100 m radius is a trade-off between blocking remote submissions and allowing tests inside large buildings.
- Scores become reliable only after several contributions. Values based on fewer than three tests or reports are labelled "early estimate".
- Android only. The core trust features (microphone, mock-GPS detection, camera) are not supported on Flutter Web.
- Notifications are in-app only (no push notifications yet).

## Roadmap

- Image hashing and on-device labelling to detect duplicate or mislabelled photos
- Wi-Fi network identifiers for better indoor verification
- Per-phone noise calibration and scheduled night-time tests
- Firebase Cloud Messaging push notifications
- Weighted scores (recent tests and residents count more) and anomaly detection
- UPI booking, roommate matching, Kannada and Hindi UI, iOS support, admin dashboard

## Author

**Prajna** (1RVU23CSE339)
B.Tech Computer Science and Engineering, RV University, Bengaluru
Faculty guide: Prof. Rakesh Kumar

[LinkedIn](https://www.linkedin.com/in/your-profile) | [GitHub](https://github.com/your-username)

## License

Add a license before making the repository public (for example MIT). If you choose not to, the code is "all rights reserved" by default.